import argparse
import ctypes
from ctypes import wintypes
import glob
import json
import os
import re
import sqlite3
import subprocess
import sys
import tempfile
import time
import urllib.parse
import winreg

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

WEBKIT_EPOCH_OFFSET = 11644473600
RECENT_COMPLETE_SEC = 5.0
TEMP_EXTS = (".crdownload", ".part", ".partial", ".opdownload", ".aria2")

TH32CS_SNAPPROCESS = 0x00000002
INVALID_HANDLE_VALUE = wintypes.HANDLE(-1).value


class PROCESSENTRY32W(ctypes.Structure):
    _fields_ = [
        ("dwSize", wintypes.DWORD),
        ("cntUsage", wintypes.DWORD),
        ("th32ProcessID", wintypes.DWORD),
        ("th32DefaultHeapID", ctypes.POINTER(wintypes.ULONG)),
        ("th32ModuleID", wintypes.DWORD),
        ("cntThreads", wintypes.DWORD),
        ("th32ParentProcessID", wintypes.DWORD),
        ("pcPriClassBase", wintypes.LONG),
        ("dwFlags", wintypes.DWORD),
        ("szExeFile", wintypes.WCHAR * 260),
    ]


_kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
_kernel32.CreateToolhelp32Snapshot.argtypes = [wintypes.DWORD, wintypes.DWORD]
_kernel32.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
_kernel32.Process32FirstW.argtypes = [wintypes.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]
_kernel32.Process32FirstW.restype = wintypes.BOOL
_kernel32.Process32NextW.argtypes = [wintypes.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]
_kernel32.Process32NextW.restype = wintypes.BOOL
_kernel32.CloseHandle.argtypes = [wintypes.HANDLE]
_kernel32.CloseHandle.restype = wintypes.BOOL


def running_process_names() -> set:
    names = set()
    snap = _kernel32.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
    if snap == INVALID_HANDLE_VALUE:
        return names
    try:
        pe = PROCESSENTRY32W()
        pe.dwSize = ctypes.sizeof(PROCESSENTRY32W)
        if _kernel32.Process32FirstW(snap, ctypes.byref(pe)):
            while True:
                names.add(pe.szExeFile.lower())
                if not _kernel32.Process32NextW(snap, ctypes.byref(pe)):
                    break
    finally:
        _kernel32.CloseHandle(snap)
    return names


def infer_browser_name(user_data_path: str) -> str:
    low = user_data_path.lower()
    if "brave-origin" in low:
        return "Brave Origin"
    if "brave-browser" in low or "bravesoftware" in low:
        return "Brave"
    if "helium" in low:
        return "Helium"
    if "edge" in low:
        return "Microsoft Edge"
    if "chrome" in low:
        return "Google Chrome"
    if "vivaldi" in low:
        return "Vivaldi"
    if "opera" in low:
        return "Opera"
    if "\\zen\\" in low:
        return "Zen"
    if "firefox" in low:
        return "Firefox"
    parts = os.path.normpath(user_data_path).split(os.sep)
    for part in reversed(parts):
        if part.lower() not in ("user data", "profiles", "default") and not part.lower().startswith("profile "):
            return part
    return "Browser"


def discover_chromium_histories():
    lad = os.path.expandvars(r"%LOCALAPPDATA%")
    results = []
    if not os.path.isdir(lad):
        return results
    patterns = [
        os.path.join(lad, "*", "User Data"),
        os.path.join(lad, "*", "*", "User Data"),
        os.path.join(os.path.expandvars(r"%APPDATA%"), "Opera Software", "*"),
    ]
    seen = set()
    for pat in patterns:
        for ud in glob.glob(pat):
            if not os.path.isdir(ud):
                continue
            low = ud.lower()
            if "\\cef\\" in low or "\\playnite\\" in low:
                continue
            candidates = [os.path.join(ud, "Default", "History")] + glob.glob(os.path.join(ud, "Profile *", "History"))
            candidates.append(os.path.join(ud, "History"))
            for h in candidates:
                if os.path.isfile(h):
                    norm = os.path.normcase(os.path.abspath(h))
                    if norm not in seen:
                        seen.add(norm)
                        results.append((infer_browser_name(ud), h))
    return results


def discover_gecko_places():
    results = []
    seen = set()
    for root in (os.path.expandvars(r"%APPDATA%"), os.path.expandvars(r"%LOCALAPPDATA%")):
        if not os.path.isdir(root):
            continue
        for pat in (
            os.path.join(root, "*", "Profiles", "*", "places.sqlite"),
            os.path.join(root, "*", "*", "Profiles", "*", "places.sqlite"),
        ):
            for p in glob.glob(pat):
                norm = os.path.normcase(os.path.abspath(p))
                if norm not in seen:
                    seen.add(norm)
                    results.append((infer_browser_name(p), p))
    return results


def discover_download_dirs():
    dirs = []
    seen = set()

    def add_dir(path_str: str):
        if not path_str:
            return
        expanded = os.path.expandvars(path_str.strip().strip('"'))
        if os.path.isdir(expanded):
            norm = os.path.normcase(os.path.abspath(expanded))
            if norm not in seen:
                seen.add(norm)
                dirs.append(os.path.abspath(expanded))

    # 1. Windows User Shell Folders (handles redirected Downloads like D:\Downloads)
    try:
        with winreg.OpenKey(
            winreg.HKEY_CURRENT_USER,
            r"SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders",
        ) as k:
            val, _ = winreg.QueryValueEx(k, "{374DE290-123F-4565-9164-39C4925E467B}")
            add_dir(val)
    except OSError:
        pass
    add_dir(r"%USERPROFILE%\Downloads")

    # 2. Chromium Preferences custom download directory
    lad = os.path.expandvars(r"%LOCALAPPDATA%")
    for pat in (
        os.path.join(lad, "*", "User Data", "*", "Preferences"),
        os.path.join(lad, "*", "*", "User Data", "*", "Preferences"),
    ):
        for pref in glob.glob(pat):
            try:
                with open(pref, "r", encoding="utf-8", errors="replace") as f:
                    data = json.load(f)
                add_dir(((data.get("download") or {}).get("default_directory")) or "")
            except Exception:
                pass

    # 3. Gecko (Zen / Firefox) prefs.js download dir & lastDir
    for root in (os.path.expandvars(r"%APPDATA%"), lad):
        for pref in glob.glob(os.path.join(root, "*", "Profiles", "*", "prefs.js")):
            try:
                txt = open(pref, "r", encoding="utf-8", errors="replace").read()
                for m in re.finditer(r'user_pref\("browser\.download\.(?:dir|lastDir)",\s*"([^"]+)"\)', txt):
                    add_dir(m.group(1).replace("\\\\", "\\"))
            except Exception:
                pass

    return dirs


def read_sqlite_readonly(db_path: str, query: str):
    tmp_fd, tmp_path = tempfile.mkstemp(prefix="ponddl_", suffix=".db")
    os.close(tmp_fd)
    try:
        for ext in ("", "-wal", "-shm"):
            src_file = db_path + ext
            if os.path.isfile(src_file):
                with open(src_file, "rb") as src, open(tmp_path + ext, "wb") as dst:
                    while True:
                        chunk = src.read(1024 * 1024)
                        if not chunk:
                            break
                        dst.write(chunk)
        con = sqlite3.connect(f"file:{tmp_path}?mode=ro", uri=True, timeout=1.0)
        try:
            return con.execute(query).fetchall()
        finally:
            con.close()
    finally:
        for ext in ("", "-wal", "-shm"):
            try:
                if os.path.exists(tmp_path + ext):
                    os.remove(tmp_path + ext)
            except OSError:
                pass


def webkit_us_to_unix(val) -> float:
    try:
        v = float(val or 0)
        if v <= 0:
            return 0.0
        return (v / 1_000_000.0) - WEBKIT_EPOCH_OFFSET
    except Exception:
        return 0.0


def file_uri_to_path(uri: str) -> str:
    if not uri:
        return ""
    if uri.lower().startswith("file:///"):
        return urllib.parse.unquote(uri[8:]).replace("/", "\\")
    return uri


def scan_chromium_downloads(now: float, histories: list, db_cache: dict):
    items = []
    seen_targets = set()
    query = (
        "SELECT guid, current_path, target_path, start_time, received_bytes, total_bytes, state, end_time "
        "FROM downloads WHERE state = 0 OR (state = 1 AND end_time > 0) "
        "ORDER BY start_time DESC LIMIT 12"
    )
    for browser_name, hist_path in histories:
        try:
            mtime = os.path.getmtime(hist_path)
        except OSError:
            continue
        cached = db_cache.get(hist_path)
        has_active_cached = bool(cached and cached.get("active"))
        has_recent_done = bool(cached and cached.get("done") and (now - cached.get("max_end", 0)) <= RECENT_COMPLETE_SEC + 1.0)
        if cached and cached.get("mtime") == mtime and not has_active_cached and not has_recent_done:
            continue
        if not cached and (now - mtime > 300):
            continue
        try:
            rows = read_sqlite_readonly(hist_path, query)
        except Exception:
            continue
        has_active = False
        has_done = False
        max_end = 0.0
        for guid, cur_path, tgt_path, start_us, recv_b, tot_b, state, end_us in rows:
            cur_path = str(cur_path or "")
            tgt_path = str(tgt_path or "")
            recv = int(recv_b or 0)
            total = int(tot_b or 0)
            if state == 1:
                end_unix = webkit_us_to_unix(end_us)
                if end_unix <= 0 or (now - end_unix) > RECENT_COMPLETE_SEC:
                    continue
                is_done = True
                has_done = True
                if end_unix > max_end:
                    max_end = end_unix
            else:
                is_done = False
                has_active = True
                if cur_path and os.path.isfile(cur_path):
                    try:
                        disk_size = os.path.getsize(cur_path)
                        if disk_size > recv:
                            recv = disk_size
                    except OSError:
                        pass
                elif cur_path and tgt_path and os.path.isfile(tgt_path) and not os.path.exists(cur_path):
                    try:
                        disk_size = os.path.getsize(tgt_path)
                        if total > 0 and disk_size >= total:
                            recv = total
                            is_done = True
                    except OSError:
                        pass

            filename = os.path.basename(tgt_path or cur_path) or browser_name
            for ext in TEMP_EXTS:
                if filename.lower().endswith(ext):
                    filename = filename[: -len(ext)]
                    break
            key = os.path.normcase(tgt_path or cur_path or guid)
            seen_targets.add(key)
            progress = 1.0 if is_done else ((min(1.0, max(0.0, recv / total))) if total > 0 else -1.0)
            items.append({
                "id": str(guid or key),
                "app": browser_name,
                "name": filename,
                "path": tgt_path or cur_path,
                "received": recv,
                "total": total,
                "progress": round(progress, 4) if progress >= 0 else -1.0,
                "done": is_done,
            })
        db_cache[hist_path] = {"mtime": mtime, "active": has_active, "done": has_done, "max_end": max_end}
    return items, seen_targets


def scan_gecko_downloads(now: float, geckos: list, db_cache: dict, seen_targets: set):
    items = []
    query = (
        "SELECT a.place_id, n.name, a.content, a.dateAdded "
        "FROM moz_annos a JOIN moz_anno_attributes n ON a.anno_attribute_id = n.id "
        "WHERE n.name IN ('downloads/destinationFileURI', 'downloads/metaData') "
        "ORDER BY a.dateAdded DESC LIMIT 30"
    )
    for browser_name, db_path in geckos:
        try:
            mtime = max(
                os.path.getmtime(db_path),
                os.path.getmtime(db_path + "-wal") if os.path.isfile(db_path + "-wal") else 0.0,
            )
        except OSError:
            continue
        cached = db_cache.get(db_path)
        has_active_cached = bool(cached and cached.get("active"))
        has_recent_done = bool(cached and cached.get("done") and (now - cached.get("max_end", 0)) <= RECENT_COMPLETE_SEC + 1.0)
        if cached and cached.get("mtime") == mtime and not has_active_cached and not has_recent_done:
            continue
        if not cached and (now - mtime > 300):
            continue
        try:
            rows = read_sqlite_readonly(db_path, query)
        except Exception:
            continue

        grouped = {}
        for place_id, attr_name, content, date_added in rows:
            g = grouped.setdefault(place_id, {"date": date_added})
            if attr_name == "downloads/destinationFileURI":
                g["uri"] = str(content or "")
            elif attr_name == "downloads/metaData":
                try:
                    g["meta"] = json.loads(content)
                except Exception:
                    pass

        has_active = False
        has_done = False
        max_end = 0.0
        for place_id, g in grouped.items():
            meta = g.get("meta") or {}
            dest_path = file_uri_to_path(g.get("uri") or "")
            if not dest_path:
                continue
            state = meta.get("state")
            total = int(meta.get("fileSize") or 0)
            part_path = dest_path + ".part"
            if state == 0 or os.path.isfile(part_path):
                is_done = False
                has_active = True
                recv = 0
                if os.path.isfile(part_path):
                    try:
                        recv = os.path.getsize(part_path)
                    except OSError:
                        pass
            elif state == 1:
                end_sec = float(meta.get("endTime") or 0) / 1000.0
                if end_sec <= 0 or (now - end_sec) > RECENT_COMPLETE_SEC:
                    continue
                is_done = True
                has_done = True
                recv = total
                if end_sec > max_end:
                    max_end = end_sec
            else:
                continue

            key = os.path.normcase(dest_path)
            seen_targets.add(key)
            if os.path.isfile(part_path):
                seen_targets.add(os.path.normcase(part_path))
            progress = 1.0 if is_done else ((min(1.0, max(0.0, recv / total))) if total > 0 else -1.0)
            items.append({
                "id": f"gecko_{place_id}",
                "app": browser_name,
                "name": os.path.basename(dest_path) or browser_name,
                "path": dest_path,
                "received": recv,
                "total": total,
                "progress": round(progress, 4) if progress >= 0 else -1.0,
                "done": is_done,
            })
        db_cache[db_path] = {"mtime": mtime, "active": has_active, "done": has_done, "max_end": max_end}
    return items


def scan_download_dirs(now: float, download_dirs: list, seen_targets: set, names: set):
    items = []
    app_guess = "Browser"
    if "zen.exe" in names:
        app_guess = "Zen"
    elif "firefox.exe" in names:
        app_guess = "Firefox"
    elif "brave.exe" in names:
        app_guess = "Brave Origin" if os.path.isdir(os.path.expandvars(r"%LOCALAPPDATA%\BraveSoftware\Brave-Origin")) else "Brave"
    elif "helium.exe" in names:
        app_guess = "Helium"
    elif "msedge.exe" in names:
        app_guess = "Microsoft Edge"
    elif "chrome.exe" in names:
        app_guess = "Google Chrome"

    for dl_dir in download_dirs:
        if not os.path.isdir(dl_dir):
            continue
        try:
            entries = os.scandir(dl_dir)
        except OSError:
            continue
        for entry in entries:
            if not entry.is_file():
                continue
            low = entry.name.lower()
            matched_ext = ""
            for ext in TEMP_EXTS:
                if low.endswith(ext):
                    matched_ext = ext
                    break
            if not matched_ext:
                continue
            try:
                st = entry.stat()
            except OSError:
                continue
            if now - st.st_mtime > 1800:
                continue
            clean_name = entry.name[: -len(matched_ext)]
            base_target = os.path.normcase(os.path.join(dl_dir, clean_name))
            full_norm = os.path.normcase(entry.path)
            if base_target in seen_targets or full_norm in seen_targets:
                continue
            seen_targets.add(full_norm)
            items.append({
                "id": full_norm,
                "app": app_guess,
                "name": clean_name or entry.name,
                "path": entry.path,
                "received": int(st.st_size),
                "total": 0,
                "progress": -1.0,
                "done": False,
            })
    return items


def check_store_downloads(names: set, store_cache: dict, now: float):
    # Only query Delivery Optimization when Microsoft Store is running or a job was recently active
    store_running = "winstore.app.exe" in names
    had_active = bool(store_cache.get("active"))
    last_check = float(store_cache.get("lastCheck", 0.0))
    if not store_running and not had_active:
        return []
    if now - last_check < (0.8 if had_active else 1.5):
        return store_cache.get("items", [])

    store_cache["lastCheck"] = now
    items = []
    try:
        out = subprocess.check_output(
            [
                "powershell.exe",
                "-NoProfile",
                "-Command",
                "Get-DeliveryOptimizationStatus -ErrorAction SilentlyContinue | Select-Object FileId,Status,TotalBytes,BytesFromPeers,BytesFromHttp,PercentComplete | ConvertTo-Json -Compress",
            ],
            creationflags=subprocess.CREATE_NO_WINDOW,
            stderr=subprocess.DEVNULL,
            timeout=2.5,
            text=True,
        ).strip()
        if out:
            raw = json.loads(out)
            jobs = raw if isinstance(raw, list) else [raw]
            for j in jobs:
                if not isinstance(j, dict):
                    continue
                status = str(j.get("Status") or "").lower()
                if status not in ("transferring", "connecting", "caching"):
                    continue
                total = int(j.get("TotalBytes") or 0)
                recv = int(j.get("BytesFromHttp") or 0) + int(j.get("BytesFromPeers") or 0)
                pct = float(j.get("PercentComplete") or 0.0) / 100.0
                if total > 0 and pct <= 0:
                    pct = min(1.0, max(0.0, recv / total))
                fid = str(j.get("FileId") or "store")
                items.append({
                    "id": f"store_{fid}",
                    "app": "Microsoft Store",
                    "name": "Microsoft Store",
                    "path": "",
                    "received": recv,
                    "total": total,
                    "progress": round(min(1.0, max(0.0, pct)), 4) if (total > 0 or pct > 0) else -1.0,
                    "done": False,
                })
    except Exception:
        pass
    store_cache["items"] = items
    store_cache["active"] = bool(items)
    return items


def check_windows_update_active(now: float, names: set) -> bool:
    sd_dl = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "SoftwareDistribution", "Download")
    try:
        if os.path.isdir(sd_dl):
            for entry in os.scandir(sd_dl):
                try:
                    if now - entry.stat().st_mtime <= 15.0:
                        return True
                except OSError:
                    pass
    except OSError:
        pass

    if "winget.exe" in names:
        try:
            cmd_out = subprocess.check_output(
                [
                    "powershell.exe",
                    "-NoProfile",
                    "-Command",
                    "(Get-CimInstance Win32_Process -Filter \"Name='winget.exe'\").CommandLine",
                ],
                creationflags=subprocess.CREATE_NO_WINDOW,
                stderr=subprocess.DEVNULL,
                timeout=2,
                text=True,
            ).lower()
            if any(tok in cmd_out for tok in ("upgrade", "install")):
                return True
        except Exception:
            pass
    if "tiworker.exe" in names and "trustedinstaller.exe" in names and "mousocoreworker.exe" in names:
        return True
    return False


def scan_abdm_downloads(now: float, seen_targets: set):
    items = []
    db_dir = os.path.expandvars(r"%USERPROFILE%\.abdm\config\download_db")
    dl_list_dir = os.path.join(db_dir, "downloadlist")
    parts_dir = os.path.join(db_dir, "parts")
    if not os.path.isdir(dl_list_dir):
        return items

    try:
        entries = [e for e in os.scandir(dl_list_dir) if e.is_file() and e.name.endswith(".json")]
    except OSError:
        return items

    entries.sort(key=lambda e: e.stat().st_mtime, reverse=True)
    for entry in entries[:20]:
        try:
            st = entry.stat()
        except OSError:
            continue
        if now - st.st_mtime > 86400:
            continue
        try:
            with open(entry.path, "r", encoding="utf-8", errors="replace") as f:
                data = json.load(f)
        except Exception:
            continue
        if not isinstance(data, dict):
            continue

        status = str(data.get("status") or "").strip().lower()
        is_active = status in ("downloading", "resuming", "starting", "creatingfile", "allocating", "connecting")
        is_done = False
        if status == "completed":
            comp_sec = float(data.get("completeTime") or 0) / 1000.0
            if comp_sec <= 0 or (now - comp_sec) > RECENT_COMPLETE_SEC:
                continue
            is_done = True
        elif not is_active:
            continue

        item_id = str(data.get("id") or entry.name[:-5])
        name = str(data.get("name") or "Download")
        folder = str(data.get("folder") or "")
        full_path = os.path.join(folder, name) if folder else name
        total = int(data.get("contentLength") or 0)
        if total < 0:
            total = 0

        recv = total if is_done else 0
        if not is_done:
            parts_file = os.path.join(parts_dir, f"{item_id}.json")
            if os.path.isfile(parts_file):
                try:
                    with open(parts_file, "r", encoding="utf-8", errors="replace") as pf:
                        pdata = json.load(pf)
                    plist = (pdata.get("list") if isinstance(pdata, dict) else pdata) or []
                    if isinstance(plist, list) and plist:
                        calc_recv = 0
                        max_to = 0
                        for p in plist:
                            if not isinstance(p, dict):
                                continue
                            p_from = int(p.get("from", p.get("start", 0)) or 0)
                            p_cur = int(p.get("current", p_from) or p_from)
                            p_to = int(p.get("to", p.get("end", 0)) or 0)
                            if p_cur > p_from:
                                calc_recv += (p_cur - p_from)
                            if p_to > max_to:
                                max_to = p_to
                        recv = calc_recv
                        if total <= 0 and max_to > 0:
                            total = max_to + 1
                except Exception:
                    pass

        seen_targets.add(os.path.normcase(full_path))
        progress = 1.0 if is_done else ((min(1.0, max(0.0, recv / total))) if total > 0 else -1.0)
        items.append({
            "id": f"abdm_{item_id}",
            "app": "AB Download Manager",
            "name": name,
            "path": full_path,
            "received": recv,
            "total": total,
            "progress": round(progress, 4) if progress >= 0 else -1.0,
            "done": is_done,
        })
    return items


def collect_snapshot(histories: list, geckos: list, download_dirs: list, db_cache: dict, store_cache: dict) -> dict:
    now = time.time()
    names = running_process_names()
    downloads, seen = scan_chromium_downloads(now, histories, db_cache)
    downloads.extend(scan_gecko_downloads(now, geckos, db_cache, seen))
    downloads.extend(scan_abdm_downloads(now, seen))
    downloads.extend(scan_download_dirs(now, download_dirs, seen, names))
    downloads.extend(check_store_downloads(names, store_cache, now))
    win_updating = check_windows_update_active(now, names)
    return {
        "downloads": downloads,
        "windowsUpdating": win_updating,
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--watch", action="store_true")
    args = parser.parse_args()

    histories = discover_chromium_histories()
    geckos = discover_gecko_places()
    download_dirs = discover_download_dirs()
    db_cache = {}
    store_cache = {}
    last_refresh = time.time()
    last_payload = ""

    while True:
        now = time.time()
        if now - last_refresh > 45:
            histories = discover_chromium_histories()
            geckos = discover_gecko_places()
            download_dirs = discover_download_dirs()
            last_refresh = now
        snap = collect_snapshot(histories, geckos, download_dirs, db_cache, store_cache)
        payload = json.dumps(snap, ensure_ascii=False)
        if not args.watch:
            print(payload, flush=True)
            return
        if payload != last_payload:
            try:
                print(payload, flush=True)
            except BrokenPipeError:
                return
            last_payload = payload
        active = bool(snap["downloads"] or snap["windowsUpdating"])
        time.sleep(0.75 if active else 1.5)


if __name__ == "__main__":
    main()

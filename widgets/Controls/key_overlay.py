"""Lightweight Windows global keyboard & mouse overlay hook for LittlePond (YASB 3.0).

Uses Win32 SetWindowsHookExW(WH_KEYBOARD_LL & WH_MOUSE_LL) via ctypes (pure Python
stdlib, zero external dependencies) to emit pressed keys, key combinations, mouse
clicks (Left, Middle, Right, Side/Thumb M4 & M5), and scroll wheel events as JSON
lines (jsonLines format) for KeyOverlayWindow.qml.

Design notes:
- Hook callbacks only enqueue compact raw tuples and immediately call CallNextHookEx,
  guaranteeing sub-millisecond latency with zero input lag.
- WM_MOUSEMOVE is ignored inside the mouse hook callback so cursor movement adds
  virtually zero CPU or queue traffic.
- A background worker formats labels, tracks active modifiers and held mouse buttons,
  and flushes UTF-8 JSON lines.
- A parent-PID watchdog automatically unhooks and exits if YASB restarts or
  closes, preventing orphaned hooks.
"""

from __future__ import annotations

import ctypes
import ctypes.wintypes as wt
import json
import os
import queue
import sys
import threading
import time

if hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

user32 = ctypes.WinDLL("user32", use_last_error=True)
kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)

LRESULT = ctypes.c_ssize_t
ULONG_PTR = ctypes.c_size_t

WH_KEYBOARD_LL = 13
WH_MOUSE_LL = 14
WM_KEYDOWN = 0x0100
WM_KEYUP = 0x0101
WM_SYSKEYDOWN = 0x0104
WM_SYSKEYUP = 0x0105
WM_LBUTTONDOWN = 0x0201
WM_LBUTTONUP = 0x0202
WM_RBUTTONDOWN = 0x0204
WM_RBUTTONUP = 0x0205
WM_MBUTTONDOWN = 0x0207
WM_MBUTTONUP = 0x0208
WM_MOUSEWHEEL = 0x020A
WM_XBUTTONDOWN = 0x020B
WM_XBUTTONUP = 0x020C
WM_QUIT = 0x0012
MAPVK_VK_TO_CHAR = 2
SYNCHRONIZE = 0x00100000
WAIT_OBJECT_0 = 0x00000000


class KBDLLHOOKSTRUCT(ctypes.Structure):
    _fields_ = [
        ("vkCode", wt.DWORD),
        ("scanCode", wt.DWORD),
        ("flags", wt.DWORD),
        ("time", wt.DWORD),
        ("dwExtraInfo", ULONG_PTR),
    ]


class MSLLHOOKSTRUCT(ctypes.Structure):
    _fields_ = [
        ("pt", wt.POINT),
        ("mouseData", wt.DWORD),
        ("flags", wt.DWORD),
        ("time", wt.DWORD),
        ("dwExtraInfo", ULONG_PTR),
    ]


HOOKPROC = ctypes.WINFUNCTYPE(LRESULT, ctypes.c_int, wt.WPARAM, wt.LPARAM)

user32.SetWindowsHookExW.argtypes = [ctypes.c_int, HOOKPROC, wt.HINSTANCE, wt.DWORD]
user32.SetWindowsHookExW.restype = wt.HHOOK
user32.UnhookWindowsHookEx.argtypes = [wt.HHOOK]
user32.UnhookWindowsHookEx.restype = wt.BOOL
user32.CallNextHookEx.argtypes = [wt.HHOOK, ctypes.c_int, wt.WPARAM, wt.LPARAM]
user32.CallNextHookEx.restype = LRESULT
user32.GetMessageW.argtypes = [ctypes.POINTER(wt.MSG), wt.HWND, wt.UINT, wt.UINT]
user32.GetMessageW.restype = wt.BOOL
user32.TranslateMessage.argtypes = [ctypes.POINTER(wt.MSG)]
user32.TranslateMessage.restype = wt.BOOL
user32.DispatchMessageW.argtypes = [ctypes.POINTER(wt.MSG)]
user32.DispatchMessageW.restype = LRESULT
user32.PostThreadMessageW.argtypes = [wt.DWORD, wt.UINT, wt.WPARAM, wt.LPARAM]
user32.PostThreadMessageW.restype = wt.BOOL
user32.GetAsyncKeyState.argtypes = [ctypes.c_int]
user32.GetAsyncKeyState.restype = ctypes.c_short
user32.MapVirtualKeyW.argtypes = [wt.UINT, wt.UINT]
user32.MapVirtualKeyW.restype = wt.UINT

kernel32.GetCurrentThreadId.argtypes = []
kernel32.GetCurrentThreadId.restype = wt.DWORD
kernel32.OpenProcess.argtypes = [wt.DWORD, wt.BOOL, wt.DWORD]
kernel32.OpenProcess.restype = wt.HANDLE
kernel32.WaitForSingleObject.argtypes = [wt.HANDLE, wt.DWORD]
kernel32.WaitForSingleObject.restype = wt.DWORD
kernel32.CloseHandle.argtypes = [wt.HANDLE]
kernel32.CloseHandle.restype = wt.BOOL


MOD_VK_MAP = {
    0x11: "Ctrl",
    0xA2: "Ctrl",
    0xA3: "Ctrl",
    0x5B: "Win",
    0x5C: "Win",
    0x12: "Alt",
    0xA4: "Alt",
    0xA5: "Alt",
    0x10: "Shift",
    0xA0: "Shift",
    0xA1: "Shift",
}

MOD_ORDER = ("Ctrl", "Win", "Alt", "Shift")

MOD_CHECK_VKS = {
    "Ctrl": (0xA2, 0xA3, 0x11),
    "Win": (0x5B, 0x5C),
    "Alt": (0xA4, 0xA5, 0x12),
    "Shift": (0xA0, 0xA1, 0x10),
}

SPECIAL_VK_NAMES = {
    0x08: "Bksp",
    0x09: "Tab",
    0x0D: "Enter",
    0x13: "Pause",
    0x14: "Caps",
    0x1B: "Esc",
    0x20: "Space",
    0x21: "PgUp",
    0x22: "PgDn",
    0x23: "End",
    0x24: "Home",
    0x25: "\u2190",
    0x26: "\u2191",
    0x27: "\u2192",
    0x28: "\u2193",
    0x2C: "PrtSc",
    0x2D: "Ins",
    0x2E: "Del",
    0x5D: "Menu",
    0x6A: "Num *",
    0x6B: "Num +",
    0x6D: "Num -",
    0x6E: "Num .",
    0x6F: "Num /",
    0x90: "NumLk",
    0x91: "ScrLk",
    0xAD: "Mute",
    0xAE: "Vol-",
    0xAF: "Vol+",
    0xB0: "Next",
    0xB1: "Prev",
    0xB2: "Stop",
    0xB3: "Play",
}

OEM_FALLBACK = {
    0xBA: ";",
    0xBB: "=",
    0xBC: ",",
    0xBD: "-",
    0xBE: ".",
    0xBF: "/",
    0xC0: "`",
    0xDB: "[",
    0xDC: "\\",
    0xDD: "]",
    0xDE: "'",
    0xE2: "\\",
}


def vk_to_label(vk: int) -> tuple[str, bool]:
    """Return (display_label, is_special_key) for a non-modifier VK code."""
    if vk in SPECIAL_VK_NAMES:
        return SPECIAL_VK_NAMES[vk], True
    if 0x70 <= vk <= 0x87:
        return f"F{vk - 0x70 + 1}", True
    if 0x60 <= vk <= 0x69:
        return f"Num {vk - 0x60}", False
    if 0x30 <= vk <= 0x39:
        return chr(vk), False
    if 0x41 <= vk <= 0x5A:
        return chr(vk), False
    if vk in OEM_FALLBACK:
        return OEM_FALLBACK[vk], False

    ch = user32.MapVirtualKeyW(vk, MAPVK_VK_TO_CHAR) & 0xFFFF
    if 32 < ch < 127:
        return chr(ch).upper(), False
    return "", False


def query_active_mods() -> set[str]:
    active: set[str] = set()
    for name, vks in MOD_CHECK_VKS.items():
        for vk in vks:
            if user32.GetAsyncKeyState(vk) & 0x8000:
                active.add(name)
                break
    return active


def emit(payload: dict) -> None:
    try:
        sys.stdout.write(json.dumps(payload, ensure_ascii=False) + "\n")
        sys.stdout.flush()
    except OSError:
        os._exit(0)


MOUSE_BUTTON_INFO = {
    "lmb": "Left",
    "mmb": "Middle",
    "rmb": "Right",
    "scroll_up": "Scroll \u2191",
    "scroll_down": "Scroll \u2193",
    "xb1": "Mouse 4",
    "xb2": "Mouse 5",
}


def main() -> int:
    # Queue tuples: ("kbd", vk, flags, is_down, ts) | ("mouse", mouse_id, action, ts)
    ev_queue: queue.Queue[tuple] = queue.Queue()
    main_tid = kernel32.GetCurrentThreadId()
    stop_flag = threading.Event()

    def watchdog() -> None:
        ppid = os.getppid()
        hproc = kernel32.OpenProcess(SYNCHRONIZE, False, ppid) if ppid > 0 else None
        try:
            while not stop_flag.is_set():
                if hproc:
                    res = kernel32.WaitForSingleObject(hproc, 400)
                    if res == WAIT_OBJECT_0:
                        user32.PostThreadMessageW(main_tid, WM_QUIT, 0, 0)
                        break
                else:
                    time.sleep(0.4)
        finally:
            if hproc:
                kernel32.CloseHandle(hproc)

    def worker() -> None:
        # Track held modifier VK codes -> timestamp of last down event.
        # Tracking per-VK prevents Left+Right release glitches and avoids
        # GetAsyncKeyState timing races during fast shortcuts.
        held_mod_vks: dict[int, float] = {}
        held_keys: set[int] = set()
        held_mouse: set[str] = set()

        def current_ordered_mods(now_ts: float, kb_flags: int = 0) -> list[str]:
            # Only prune genuinely stale modifiers (>8s old AND OS confirms up),
            # e.g. if a key-up was lost across a UAC prompt or Win+L lock screen.
            stale = [
                mvk for mvk, down_ts in held_mod_vks.items()
                if (now_ts - down_ts) > 8.0 and not (user32.GetAsyncKeyState(mvk) & 0x8000)
            ]
            for mvk in stale:
                held_mod_vks.pop(mvk, None)

            names = {MOD_VK_MAP[mvk] for mvk in held_mod_vks if mvk in MOD_VK_MAP}
            if kb_flags & 0x20:  # LLKHF_ALTDOWN
                names.add("Alt")
            return [m for m in MOD_ORDER if m in names]

        while not stop_flag.is_set():
            try:
                item = ev_queue.get(timeout=0.25)
            except queue.Empty:
                continue

            kind = item[0]
            if kind == "mouse":
                _, mouse_id, action, ts = item
                ordered_mods = current_ordered_mods(ts, 0)
                if action == "down":
                    held_mouse.add(mouse_id)
                elif action == "up":
                    held_mouse.discard(mouse_id)

                label = MOUSE_BUTTON_INFO.get(mouse_id, mouse_id)
                emit({
                    "event": "mouse",
                    "action": action,
                    "mouseId": mouse_id,
                    "key": label,
                    "mods": ordered_mods,
                    "modsStr": "+".join(ordered_mods),
                    "heldMouseCount": len(held_mouse),
                    "isShortcut": len(ordered_mods) > 0,
                    "ts": int(ts * 1000),
                })
                continue

            _, vk, flags, is_down, ts = item

            mod_name = MOD_VK_MAP.get(vk)
            if mod_name is not None:
                if is_down:
                    already_held = vk in held_mod_vks
                    held_mod_vks[vk] = ts
                    if already_held:
                        continue
                    ordered = current_ordered_mods(ts, flags)
                    emit({
                        "event": "mod_down",
                        "mods": ordered,
                        "modsStr": "+".join(ordered),
                        "key": "",
                        "combo": ordered,
                        "isModifierOnly": True,
                        "isShortcut": False,
                        "isSpecial": False,
                        "autoRepeat": False,
                        "ts": int(ts * 1000),
                    })
                else:
                    # Remove this specific VK (and generic VK counterpart if any)
                    held_mod_vks.pop(vk, None)
                    for other_vk, other_name in list(MOD_VK_MAP.items()):
                        if other_name == mod_name and other_vk in held_mod_vks:
                            if not (user32.GetAsyncKeyState(other_vk) & 0x8000):
                                held_mod_vks.pop(other_vk, None)
                    ordered = current_ordered_mods(ts, 0)
                    emit({
                        "event": "up",
                        "mods": ordered,
                        "modsStr": "+".join(ordered),
                        "heldMouseCount": len(held_mouse),
                        "ts": int(ts * 1000),
                    })
                continue

            if not is_down:
                held_keys.discard(vk)
                ordered = current_ordered_mods(ts, 0)
                emit({
                    "event": "up",
                    "mods": ordered,
                    "modsStr": "+".join(ordered),
                    "heldMouseCount": len(held_mouse),
                    "ts": int(ts * 1000),
                })
                continue

            label, is_special = vk_to_label(vk)
            if not label:
                continue

            auto_repeat = vk in held_keys
            held_keys.add(vk)

            ordered_mods = current_ordered_mods(ts, flags)

            has_cmd_mod = any(m in ("Ctrl", "Alt", "Win") for m in ordered_mods)
            has_shift = "Shift" in ordered_mods
            is_shortcut = has_cmd_mod or is_special or (has_shift and is_special)

            combo = ordered_mods + [label]
            emit({
                "event": "key",
                "mods": ordered_mods,
                "modsStr": "+".join(ordered_mods),
                "key": label,
                "combo": combo,
                "isModifierOnly": False,
                "isShortcut": is_shortcut,
                "isSpecial": is_special,
                "autoRepeat": auto_repeat,
                "ts": int(ts * 1000),
            })

    @HOOKPROC
    def ll_keyboard_proc(n_code: int, w_param: int, l_param: int) -> int:
        if n_code >= 0:
            is_down = w_param in (WM_KEYDOWN, WM_SYSKEYDOWN)
            is_up = w_param in (WM_KEYUP, WM_SYSKEYUP)
            if is_down or is_up:
                kb = ctypes.cast(l_param, ctypes.POINTER(KBDLLHOOKSTRUCT)).contents
                ev_queue.put_nowait(("kbd", int(kb.vkCode), int(kb.flags), is_down, time.time()))
        return user32.CallNextHookEx(None, n_code, w_param, l_param)

    @HOOKPROC
    def ll_mouse_proc(n_code: int, w_param: int, l_param: int) -> int:
        if n_code >= 0:
            if w_param == WM_LBUTTONDOWN:
                ev_queue.put_nowait(("mouse", "lmb", "down", time.time()))
            elif w_param == WM_LBUTTONUP:
                ev_queue.put_nowait(("mouse", "lmb", "up", time.time()))
            elif w_param == WM_RBUTTONDOWN:
                ev_queue.put_nowait(("mouse", "rmb", "down", time.time()))
            elif w_param == WM_RBUTTONUP:
                ev_queue.put_nowait(("mouse", "rmb", "up", time.time()))
            elif w_param == WM_MBUTTONDOWN:
                ev_queue.put_nowait(("mouse", "mmb", "down", time.time()))
            elif w_param == WM_MBUTTONUP:
                ev_queue.put_nowait(("mouse", "mmb", "up", time.time()))
            elif w_param == WM_MOUSEWHEEL:
                ms = ctypes.cast(l_param, ctypes.POINTER(MSLLHOOKSTRUCT)).contents
                delta = ctypes.c_short((ms.mouseData >> 16) & 0xFFFF).value
                if delta > 0:
                    ev_queue.put_nowait(("mouse", "scroll_up", "wheel", time.time()))
                elif delta < 0:
                    ev_queue.put_nowait(("mouse", "scroll_down", "wheel", time.time()))
            elif w_param == WM_XBUTTONDOWN or w_param == WM_XBUTTONUP:
                ms = ctypes.cast(l_param, ctypes.POINTER(MSLLHOOKSTRUCT)).contents
                xbtn = (ms.mouseData >> 16) & 0xFFFF
                if xbtn == 1:
                    ev_queue.put_nowait(("mouse", "xb1", "down" if w_param == WM_XBUTTONDOWN else "up", time.time()))
                elif xbtn == 2:
                    ev_queue.put_nowait(("mouse", "xb2", "down" if w_param == WM_XBUTTONDOWN else "up", time.time()))
        return user32.CallNextHookEx(None, n_code, w_param, l_param)

    t_watch = threading.Thread(target=watchdog, daemon=True)
    t_work = threading.Thread(target=worker, daemon=True)
    t_watch.start()
    t_work.start()

    kbd_hook = user32.SetWindowsHookExW(WH_KEYBOARD_LL, ll_keyboard_proc, None, 0)
    if not kbd_hook:
        err = ctypes.get_last_error()
        emit({"event": "error", "message": f"SetWindowsHookExW(KBD) failed (err={err})"})
        stop_flag.set()
        return 1

    mouse_hook = user32.SetWindowsHookExW(WH_MOUSE_LL, ll_mouse_proc, None, 0)
    if not mouse_hook:
        err = ctypes.get_last_error()
        emit({"event": "warning", "message": f"SetWindowsHookExW(MOUSE) failed (err={err})"})

    emit({"event": "ready"})

    msg = wt.MSG()
    try:
        while user32.GetMessageW(ctypes.byref(msg), None, 0, 0) > 0:
            user32.TranslateMessage(ctypes.byref(msg))
            user32.DispatchMessageW(ctypes.byref(msg))
    except KeyboardInterrupt:
        pass
    finally:
        stop_flag.set()
        user32.UnhookWindowsHookEx(kbd_hook)
        if mouse_hook:
            user32.UnhookWindowsHookEx(mouse_hook)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())

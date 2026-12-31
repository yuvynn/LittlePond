"""Lightweight Windows screenshot monitor for LittlePond (YASB 3.0).

Watches:
1. Windows Clipboard image changes via user32.GetClipboardSequenceNumber()
   (captures Win+Shift+S / Snipping Tool / PrintScreen / any copied image).
2. Windows Screenshots folders (%USERPROFILE%/Pictures/Screenshots and
   %OneDrive%/Pictures/Screenshots) for newly saved PNG/JPG/WEBP screenshots.

Writes temporary clipboard captures strictly inside the passed --data-dir
(YASB DataFolder) and prints one JSON object per line (jsonLines format).
Uses only Python standard library (zero external dependencies).
"""

from __future__ import annotations

import argparse
import ctypes
import ctypes.wintypes as wt
import hashlib
import json
import os
import struct
import sys
import time
import zlib
from pathlib import Path

# Win32 API setup
user32 = ctypes.WinDLL("user32", use_last_error=True)
kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)

user32.GetClipboardSequenceNumber.restype = wt.DWORD
user32.IsClipboardFormatAvailable.argtypes = [wt.UINT]
user32.IsClipboardFormatAvailable.restype = wt.BOOL
user32.OpenClipboard.argtypes = [wt.HWND]
user32.OpenClipboard.restype = wt.BOOL
user32.CloseClipboard.restype = wt.BOOL
user32.GetClipboardData.argtypes = [wt.UINT]
user32.GetClipboardData.restype = wt.HANDLE
user32.RegisterClipboardFormatW.argtypes = [wt.LPCWSTR]
user32.RegisterClipboardFormatW.restype = wt.UINT

kernel32.GlobalLock.argtypes = [wt.HGLOBAL]
kernel32.GlobalLock.restype = ctypes.c_void_p
kernel32.GlobalUnlock.argtypes = [wt.HGLOBAL]
kernel32.GlobalUnlock.restype = wt.BOOL
kernel32.GlobalSize.argtypes = [wt.HGLOBAL]
kernel32.GlobalSize.restype = ctypes.c_size_t

CF_DIB = 8
CF_PNG = user32.RegisterClipboardFormatW("PNG")

IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".bmp"}


def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def _encode_png(width: int, height: int, rgba_rows: bytes, has_alpha: bool) -> bytes:
    color_type = 6 if has_alpha else 2
    ihdr = struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    compressed = zlib.compress(rgba_rows, level=4)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", compressed)
        + _png_chunk(b"IEND", b"")
    )


def _dib_to_png(dib_bytes: bytes) -> bytes | None:
    if len(dib_bytes) < 40:
        return None
    header_size, width, raw_height, planes, bit_count, compression = struct.unpack_from("<IiiHHI", dib_bytes, 0)
    if width <= 0 or raw_height == 0 or planes != 1 or header_size < 40:
        return None
    if width > 10000 or abs(raw_height) > 10000:
        return None
    if bit_count not in (24, 32):
        return None
    if compression not in (0, 3):  # BI_RGB or BI_BITFIELDS
        return None

    top_down = raw_height < 0
    height = abs(raw_height)

    # Pixel data offset: BI_BITFIELDS on BITMAPINFOHEADER (40 bytes) has 3 extra DWORD masks
    pixel_offset = header_size
    if compression == 3 and header_size == 40:
        pixel_offset += 12

    if bit_count == 32:
        stride = width * 4
        needed = pixel_offset + stride * height
        if len(dib_bytes) < needed:
            return None
        # Convert BGRA rows -> RGB (force opaque for clean desktop screenshot previews)
        out = bytearray(height * (1 + width * 3))
        dst = 0
        row_indices = range(height) if top_down else range(height - 1, -1, -1)
        for y in row_indices:
            out[dst] = 0  # PNG filter type None
            dst += 1
            row_start = pixel_offset + y * stride
            row = dib_bytes[row_start : row_start + stride]
            out[dst : dst + width * 3 : 3] = row[2::4]  # R
            out[dst + 1 : dst + width * 3 : 3] = row[1::4]  # G
            out[dst + 2 : dst + width * 3 : 3] = row[0::4]  # B
            dst += width * 3
        return _encode_png(width, height, bytes(out), has_alpha=False)

    # 24-bit BGR with 4-byte row padding
    stride = (width * 3 + 3) & ~3
    needed = pixel_offset + stride * height
    if len(dib_bytes) < needed:
        return None
    out = bytearray(height * (1 + width * 3))
    dst = 0
    row_indices = range(height) if top_down else range(height - 1, -1, -1)
    for y in row_indices:
        out[dst] = 0
        dst += 1
        row_start = pixel_offset + y * stride
        row = dib_bytes[row_start : row_start + width * 3]
        out[dst : dst + width * 3 : 3] = row[2::3]
        out[dst + 1 : dst + width * 3 : 3] = row[1::3]
        out[dst + 2 : dst + width * 3 : 3] = row[0::3]
        dst += width * 3
    return _encode_png(width, height, bytes(out), has_alpha=False)


def read_clipboard_png() -> bytes | None:
    has_png = bool(CF_PNG and user32.IsClipboardFormatAvailable(CF_PNG))
    has_dib = bool(user32.IsClipboardFormatAvailable(CF_DIB))
    if not has_png and not has_dib:
        return None

    # Brief retry loop because Snipping Tool may hold clipboard lock for ~50ms
    opened = False
    for _ in range(5):
        if user32.OpenClipboard(None):
            opened = True
            break
        time.sleep(0.03)
    if not opened:
        return None

    try:
        if has_png:
            h = user32.GetClipboardData(CF_PNG)
            if h:
                sz = kernel32.GlobalSize(h)
                ptr = kernel32.GlobalLock(h)
                if ptr and sz > 16:
                    try:
                        raw = ctypes.string_at(ptr, sz)
                        if raw.startswith(b"\x89PNG\r\n\x1a\n"):
                            return raw
                    finally:
                        kernel32.GlobalUnlock(h)

        if has_dib:
            h = user32.GetClipboardData(CF_DIB)
            if h:
                sz = kernel32.GlobalSize(h)
                ptr = kernel32.GlobalLock(h)
                if ptr and sz >= 40:
                    try:
                        raw = ctypes.string_at(ptr, sz)
                        return _dib_to_png(raw)
                    finally:
                        kernel32.GlobalUnlock(h)
    finally:
        user32.CloseClipboard()
    return None


def screenshot_dirs() -> list[Path]:
    dirs: list[Path] = []
    seen: set[str] = set()
    candidates = [
        Path(os.path.expandvars(r"%USERPROFILE%\Pictures\Screenshots")),
        Path(os.path.expandvars(r"%OneDrive%\Pictures\Screenshots")),
        Path(os.path.expandvars(r"%OneDriveConsumer%\Pictures\Screenshots")),
    ]
    for p in candidates:
        try:
            if p.is_dir():
                k = str(p.resolve()).lower()
                if k not in seen:
                    seen.add(k)
                    dirs.append(p)
        except OSError:
            pass
    return dirs


def scan_existing_files(dirs: list[Path]) -> dict[str, float]:
    out: dict[str, float] = {}
    for d in dirs:
        try:
            for entry in os.scandir(d):
                if entry.is_file() and Path(entry.name).suffix.lower() in IMAGE_EXTS:
                    try:
                        out[entry.path.lower()] = entry.stat().st_mtime
                    except OSError:
                        pass
        except OSError:
            pass
    return out


def prune_old_captures(data_dir: Path, keep: int = 3) -> None:
    try:
        caps = sorted(
            data_dir.glob("shot_*.png"),
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )
        for old in caps[keep:]:
            try:
                old.unlink()
            except OSError:
                pass
    except OSError:
        pass


def emit(payload: dict) -> None:
    sys.stdout.write(json.dumps(payload, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def is_self_copy_active(marker_file: Path) -> bool:
    try:
        if marker_file.is_file():
            age = time.time() - marker_file.stat().st_mtime
            if -1.0 <= age <= 2.5:
                return True
    except OSError:
        pass
    return False


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--data-dir", required=True)
    args = parser.parse_args()

    data_dir = Path(args.data_dir)
    data_dir.mkdir(parents=True, exist_ok=True)
    marker_file = data_dir / ".self_copy"

    dirs = screenshot_dirs()
    known_files = scan_existing_files(dirs)
    last_seq = user32.GetClipboardSequenceNumber()
    last_hash = ""
    last_emit_ts = 0.0
    file_check_tick = 0

    while True:
        try:
            # 1. Check clipboard sequence number (ultra-lightweight syscall)
            seq = user32.GetClipboardSequenceNumber()
            if seq != last_seq:
                last_seq = seq
                if not is_self_copy_active(marker_file):
                    # Small settle delay so Snipping Tool finishes writing all formats
                    time.sleep(0.08)
                    png = read_clipboard_png()
                    if png and len(png) > 64:
                        h = hashlib.md5(png).hexdigest()
                        now = time.time()
                        if h != last_hash or (now - last_emit_ts) > 2.5:
                            ts_ms = int(now * 1000)
                            out_path = data_dir / f"shot_{ts_ms}.png"
                            out_path.write_bytes(png)
                            prune_old_captures(data_dir, keep=3)
                            last_hash = h
                            last_emit_ts = now
                            emit({
                                "path": str(out_path),
                                "name": out_path.name,
                                "source": "clipboard",
                                "ts": ts_ms,
                            })

            # 2. Check Screenshots folders every ~0.6s for saved screenshot files
            file_check_tick += 1
            if file_check_tick >= 3:
                file_check_tick = 0
                current = scan_existing_files(dirs)
                newest_path = None
                newest_mtime = 0.0
                for low_path, mtime in current.items():
                    prev_mtime = known_files.get(low_path)
                    if prev_mtime is None or mtime > prev_mtime + 0.5:
                        if mtime > newest_mtime:
                            newest_mtime = mtime
                            newest_path = low_path
                known_files = current

                if newest_path:
                    # Wait briefly for file write flush
                    time.sleep(0.12)
                    p = Path(newest_path)
                    if p.is_file() and p.stat().st_size > 64:
                        now = time.time()
                        ts_ms = int(now * 1000)
                        # If clipboard just fired < 2.2s ago, upgrade file path silently without re-flashing
                        is_upgrade = (now - last_emit_ts) < 2.2
                        last_emit_ts = now
                        emit({
                            "path": str(p),
                            "name": p.name,
                            "source": "file",
                            "upgrade": is_upgrade,
                            "ts": ts_ms,
                        })
        except Exception:
            pass

        time.sleep(0.20)


if __name__ == "__main__":
    sys.exit(main())

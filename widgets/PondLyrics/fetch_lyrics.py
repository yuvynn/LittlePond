import argparse
import base64
import hashlib
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request
from difflib import SequenceMatcher

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

USER_AGENT = "PondLyrics/1.0 (https://github.com/amnweb/yasb)"
CACHE_NEGATIVE_TTL = 12 * 3600

NOISE_BRACKETS_RE = re.compile(
    r"[\(\[\{]\s*(?:"
    r"official\s*(?:music\s*)?(?:video|audio|lyric(?:s)?(?:\s*video)?|visualizer|mv)|"
    r"lyric(?:s)?(?:\s*video)?|audio(?:\s*only)?|music\s*video|m/?v|visualizer|"
    r"live(?:\s+at\b[^)\]\}]*)?|remaster(?:ed)?(?:\s+\d{4})?|\d{4}\s*remaster(?:ed)?|"
    r"hd|4k|hq|explicit|clean|radio\s*edit|single\s*version|album\s*version|"
    r"sped\s*up|slowed(?:\s*\+?\s*reverb)?|nightcore"
    r")\s*[\)\]\}]",
    re.IGNORECASE,
)
FEAT_RE = re.compile(
    r"[\(\[\{]?\s*\b(?:feat|ft|featuring)\.?\s+[^)\]\}-]+[\)\]\}]?",
    re.IGNORECASE,
)
NON_SONG_RE = re.compile(
    r"\b(?:tutorial|walkthrough|gameplay|podcast|livestream|live\s*stream|"
    r"episode\s*\d+|ep\.?\s*\d+|unboxing|review|highlight(?:s)?|interview|"
    r"trailer|teaser|full\s*album|playlist|mix\s*\d+)\b",
    re.IGNORECASE,
)
LRC_LINE_TAG_RE = re.compile(r"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]")
WORD_TAG_RE = re.compile(r"<(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?>")
YRC_LINE_RE = re.compile(r"^\[(\d+),(\d+)\](.+)$")
YRC_WORD_RE = re.compile(r"\((\d+),(\d+),(\d+)\)([^(]*)")
META_TAG_RE = re.compile(r"^\[(?:ti|ar|al|au|by|length|offset|re|ve):.*\]$", re.IGNORECASE)
OFFSET_TAG_RE = re.compile(r"^\[offset:\s*([+-]?\d+)\s*\]$", re.IGNORECASE)
CREDIT_LINE_RE = re.compile(
    r"^(?:作词|作曲|编曲|制作人?|监制|出品|统筹|混音|母带|录音|和声|词|曲|歌词贡献|翻译|校对|Vocal|Producer|Lyrics?\s*by|Written\s*by)\s*[:：]",
    re.IGNORECASE,
)


def clean_title(text: str) -> str:
    s = (text or "").strip()
    s = NOISE_BRACKETS_RE.sub("", s)
    s = FEAT_RE.sub("", s)
    s = re.sub(r"\s*[-|]\s*(?:official\s*(?:music\s*)?(?:video|audio)|lyrics?|m/?v)\s*$", "", s, flags=re.IGNORECASE)
    s = re.sub(r"\s+", " ", s).strip(" -|/")
    return s


def clean_artist(text: str) -> str:
    s = (text or "").strip()
    s = re.sub(r"\s*-\s*Topic$", "", s, flags=re.IGNORECASE)
    s = re.sub(r"VEVO$", "", s, flags=re.IGNORECASE)
    s = re.sub(r"\s+Official$", "", s, flags=re.IGNORECASE)
    s = FEAT_RE.sub("", s)
    s = re.sub(r"\s+", " ", s).strip(" ,;-")
    return s


def split_artist_title(raw_title: str, raw_artist: str):
    c_title = clean_title(raw_title)
    c_artist = clean_artist(raw_artist)

    pairs = []
    if c_artist and c_title:
        pairs.append((c_artist, c_title))

    for sep in [" - ", " — ", " – ", " | "]:
        if sep in c_title:
            left, right = c_title.split(sep, 1)
            left_a = clean_artist(left)
            right_t = clean_title(right)
            if left_a and right_t:
                if (not c_artist) or (c_artist.lower() in left_a.lower()) or any(
                    k in (raw_artist or "").lower()
                    for k in ("youtube", "topic", "vevo", "official", "music", "records", "channel")
                ):
                    pairs.insert(0, (left_a, right_t))
                else:
                    pairs.append((left_a, right_t))
            break

    # Also add primary artist split (before comma / & / x) as fallback
    expanded = []
    seen = set()
    for a, t in pairs:
        if (a.lower(), t.lower()) not in seen:
            seen.add((a.lower(), t.lower()))
            expanded.append((a, t))
        primary_a = re.split(r"\s*(?:,|&|\bx\b|\band\b)\s*", a, maxsplit=1, flags=re.IGNORECASE)[0].strip()
        if primary_a and primary_a.lower() != a.lower():
            if (primary_a.lower(), t.lower()) not in seen:
                seen.add((primary_a.lower(), t.lower()))
                expanded.append((primary_a, t))
    return expanded


def norm(text: str) -> str:
    s = clean_title(text).lower()
    s = re.sub(r"[^\w\s]", "", s, flags=re.UNICODE)
    s = re.sub(r"\s+", " ", s).strip()
    return s


def similarity(a: str, b: str) -> float:
    na, nb = norm(a), norm(b)
    if not na or not nb:
        return 0.0
    if na == nb:
        return 1.0
    if na in nb or nb in na:
        shorter = min(len(na), len(nb))
        longer = max(len(na), len(nb))
        if shorter / max(1, longer) >= 0.5:
            return 0.88
    return SequenceMatcher(None, na, nb).ratio()


def _parse_tag_time(mins_s: str, secs_s: str, frac_s: str) -> float:
    mins = int(mins_s)
    secs = int(secs_s)
    frac_str = frac_s or "0"
    if len(frac_str) == 1:
        frac = int(frac_str) / 10.0
    elif len(frac_str) == 2:
        frac = int(frac_str) / 100.0
    else:
        frac = int(frac_str[:3]) / 1000.0
    return max(0.0, mins * 60.0 + secs + frac)


def _normalize_yrc_text(s: str) -> str:
    return (s or "").replace("（", "(").replace("）", ")")


def parse_yrc(yrc_text: str):
    if not yrc_text or not isinstance(yrc_text, str):
        return []
    lines = []
    for raw_line in yrc_text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("{"):
            continue
        m_line = YRC_LINE_RE.match(line)
        if not m_line:
            continue
        line_start = int(m_line.group(1)) / 1000.0
        line_dur = max(0.1, int(m_line.group(2)) / 1000.0)
        body = m_line.group(3)
        words = []
        full_parts = []
        for m_w in YRC_WORD_RE.finditer(body):
            w_start = int(m_w.group(1)) / 1000.0
            w_dur = max(0.02, int(m_w.group(2)) / 1000.0)
            w_txt = _normalize_yrc_text(m_w.group(4))
            if not w_txt:
                continue
            words.append({
                "time": round(w_start, 3),
                "duration": round(w_dur, 3),
                "text": w_txt,
            })
            full_parts.append(w_txt)
        full_text = "".join(full_parts).strip()
        if not full_text or CREDIT_LINE_RE.match(full_text):
            continue
        lines.append({
            "time": round(line_start, 3),
            "duration": round(line_dur, 3),
            "text": full_text,
            "words": words,
        })
    lines.sort(key=lambda item: item["time"])
    return lines


def parse_lrc(lrc_text: str):
    if not lrc_text or not isinstance(lrc_text, str):
        return []
    offset_sec = 0.0
    lines = []
    for raw_line in lrc_text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        m_off = OFFSET_TAG_RE.match(line)
        if m_off:
            try:
                offset_sec = int(m_off.group(1)) / 1000.0
            except ValueError:
                pass
            continue
        if META_TAG_RE.match(line):
            continue
        tags = list(LRC_LINE_TAG_RE.finditer(line))
        if not tags:
            continue
        raw_lyric = LRC_LINE_TAG_RE.sub("", line).strip()
        word_matches = list(WORD_TAG_RE.finditer(raw_lyric))
        if word_matches:
            plain_text = WORD_TAG_RE.sub("", raw_lyric).strip()
        else:
            plain_text = raw_lyric
        if not plain_text or CREDIT_LINE_RE.match(plain_text):
            continue

        for m in tags:
            t = _parse_tag_time(m.group(1), m.group(2), m.group(3) or "0")
            parsed_words = []
            if word_matches and len(tags) == 1:
                segments = []
                for idx_w, wm in enumerate(word_matches):
                    wt = _parse_tag_time(wm.group(1), wm.group(2), wm.group(3) or "0")
                    start_pos = wm.end()
                    end_pos = word_matches[idx_w + 1].start() if idx_w + 1 < len(word_matches) else len(raw_lyric)
                    w_txt = raw_lyric[start_pos:end_pos]
                    if w_txt:
                        segments.append((wt, w_txt))
                for idx_s, (wt, w_txt) in enumerate(segments):
                    next_wt = segments[idx_s + 1][0] if idx_s + 1 < len(segments) else (wt + max(0.25, len(w_txt) * 0.065))
                    w_dur = max(0.05, next_wt - wt)
                    parsed_words.append({
                        "time": round(wt, 3),
                        "duration": round(w_dur, 3),
                        "text": w_txt,
                    })
            lines.append((t, plain_text, parsed_words))

    if offset_sec != 0.0:
        shifted = []
        for t, txt, wlist in lines:
            nt = max(0.0, t - offset_sec)
            nw = [
                {"time": round(max(0.0, w["time"] - offset_sec), 3), "duration": w["duration"], "text": w["text"]}
                for w in wlist
            ]
            shifted.append((nt, txt, nw))
        lines = shifted

    lines.sort(key=lambda item: item[0])
    # Deduplicate identical timestamp+text entries
    deduped = []
    for t, txt, wlist in lines:
        if deduped and abs(deduped[-1]["time"] - t) < 0.05 and deduped[-1]["text"] == txt:
            continue
        entry = {"time": round(t, 3), "text": txt}
        if wlist:
            entry["words"] = wlist
        deduped.append(entry)
    return deduped


def http_get_json(url: str, headers=None, timeout=6):
    hdrs = {"User-Agent": USER_AGENT, "Accept": "application/json"}
    if headers:
        hdrs.update(headers)
    req = urllib.request.Request(url, headers=hdrs)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read().decode("utf-8", "replace")
        return json.loads(raw)


def score_candidate(q_artist: str, q_title: str, q_dur: float, c_artist: str, c_title: str, c_dur: float) -> float:
    t_sim = similarity(q_title, c_title)
    if c_artist and " - " in c_title:
        stripped = c_title.split(" - ", 1)[1].strip()
        t_sim = max(t_sim, similarity(q_title, stripped))
    if q_artist and c_title.lower().startswith(q_artist.lower() + " - "):
        t_sim = max(t_sim, similarity(q_title, c_title[len(q_artist) + 3 :].strip()))
    if t_sim < 0.72:
        return -1.0
    a_sim = similarity(q_artist, c_artist) if q_artist else 0.75
    if q_artist and a_sim < 0.55:
        return -1.0

    dur_score = 0.0
    if q_dur > 0 and c_dur > 0:
        diff = abs(q_dur - c_dur)
        if diff > 25.0 and not (t_sim >= 0.96 and a_sim >= 0.92 and diff <= 45.0):
            return -1.0
        if diff <= 3.0:
            dur_score = 0.25
        elif diff <= 8.0:
            dur_score = 0.15
        elif diff <= 15.0:
            dur_score = 0.05
        else:
            dur_score = -0.15

    return t_sim * 0.6 + a_sim * 0.4 + dur_score


def fetch_lrclib(artist: str, title: str, album: str, duration: float):
    # 1. Exact get
    params = {"artist_name": artist, "track_name": title}
    if album:
        params["album_name"] = album
    if duration > 0:
        params["duration"] = str(int(round(duration)))
    try:
        data = http_get_json("https://lrclib.net/api/get?" + urllib.parse.urlencode(params))
        if data and not data.get("instrumental") and data.get("syncedLyrics"):
            parsed = parse_lrc(data["syncedLyrics"])
            if len(parsed) >= 3:
                return {
                    "found": True,
                    "source": "LRCLIB",
                    "wordSynced": any("words" in ln and ln["words"] for ln in parsed),
                    "title": data.get("trackName") or title,
                    "artist": data.get("artistName") or artist,
                    "lines": parsed,
                }
    except Exception:
        pass

    # 2. Search fallback
    try:
        q = f"{artist} {title}".strip()
        results = http_get_json("https://lrclib.net/api/search?" + urllib.parse.urlencode({"q": q}))
        if not isinstance(results, list):
            return None
        best = None
        best_score = 0.0
        for item in results:
            if not item or item.get("instrumental") or not item.get("syncedLyrics"):
                continue
            sc = score_candidate(
                artist,
                title,
                duration,
                item.get("artistName") or "",
                item.get("trackName") or "",
                float(item.get("duration") or 0),
            )
            if sc > best_score:
                parsed = parse_lrc(item["syncedLyrics"])
                if len(parsed) >= 3:
                    best_score = sc
                    best = {
                        "found": True,
                        "source": "LRCLIB",
                        "wordSynced": any("words" in ln and ln["words"] for ln in parsed),
                        "title": item.get("trackName") or title,
                        "artist": item.get("artistName") or artist,
                        "lines": parsed,
                    }
        if best:
            return best
    except Exception:
        pass
    return None


def fetch_netease(artist: str, title: str, duration: float):
    lrc_fallback = None
    try:
        q = f"{artist} {title}".strip()
        url = "https://music.163.com/api/search/get?" + urllib.parse.urlencode({"s": q, "type": 1, "limit": 8})
        sr = http_get_json(url, headers={"Referer": "https://music.163.com/"})
        songs = (sr.get("result") or {}).get("songs") or []
        ranked = []
        for s in songs:
            if not s or not s.get("id"):
                continue
            c_title = s.get("name") or ""
            artists_list = s.get("artists") or []
            c_artist = ", ".join(a.get("name", "") for a in artists_list if a.get("name"))
            c_dur = float(s.get("duration") or 0) / 1000.0
            sc = score_candidate(artist, title, duration, c_artist, c_title, c_dur)
            if sc > 0:
                ranked.append((sc, s["id"], c_title, c_artist))
        ranked.sort(key=lambda x: x[0], reverse=True)
        for _, sid, c_title, c_artist in ranked[:3]:
            lyr = http_get_json(
                f"https://music.163.com/api/song/lyric?id={sid}&lv=-1&kv=-1&tv=-1&yv=-1",
                headers={"Referer": "https://music.163.com/"},
            )
            raw_yrc = ((lyr or {}).get("yrc") or {}).get("lyric") or ""
            parsed_yrc = parse_yrc(raw_yrc)
            if len(parsed_yrc) >= 3:
                return {
                    "found": True,
                    "source": "NetEase YRC",
                    "wordSynced": True,
                    "title": c_title or title,
                    "artist": c_artist or artist,
                    "lines": parsed_yrc,
                }
            if lrc_fallback is None:
                raw_lrc = ((lyr or {}).get("lrc") or {}).get("lyric") or ""
                parsed = parse_lrc(raw_lrc)
                if len(parsed) >= 3:
                    lrc_fallback = {
                        "found": True,
                        "source": "NetEase",
                        "wordSynced": any("words" in ln and ln["words"] for ln in parsed),
                        "title": c_title or title,
                        "artist": c_artist or artist,
                        "lines": parsed,
                    }
    except Exception:
        pass
    return lrc_fallback


def fetch_kugou(artist: str, title: str, duration: float):
    try:
        kw = f"{artist} - {title}".strip(" -")
        url = "https://lyrics.kugou.com/search?" + urllib.parse.urlencode(
            {"ver": 1, "man": "yes", "client": "pc", "keyword": kw}
        )
        sr = http_get_json(url)
        cands = sr.get("candidates") or []
        ranked = []
        for c in cands:
            if not c or not c.get("id") or not c.get("accesskey"):
                continue
            c_title = c.get("song") or ""
            c_artist = c.get("singer") or ""
            c_dur = float(c.get("duration") or 0) / 1000.0
            sc = score_candidate(artist, title, duration, c_artist, c_title, c_dur)
            if sc > 0:
                ranked.append((sc, c["id"], c["accesskey"], c_title, c_artist))
        ranked.sort(key=lambda x: x[0], reverse=True)
        for _, cid, key, c_title, c_artist in ranked[:2]:
            dl_url = "https://lyrics.kugou.com/download?" + urllib.parse.urlencode(
                {"ver": 1, "client": "pc", "id": cid, "accesskey": key, "fmt": "lrc", "charset": "utf8"}
            )
            dl = http_get_json(dl_url)
            content = (dl or {}).get("content") or ""
            if not content:
                continue
            raw_lrc = base64.b64decode(content).decode("utf-8", "replace")
            parsed = parse_lrc(raw_lrc)
            if len(parsed) >= 3:
                return {
                    "found": True,
                    "source": "KuGou",
                    "title": c_title or title,
                    "artist": c_artist or artist,
                    "lines": parsed,
                }
    except Exception:
        pass
    return None


def cache_path_for(cache_dir: str, key: str) -> str:
    digest = hashlib.sha1(key.encode("utf-8")).hexdigest()[:20]
    return os.path.join(cache_dir, f"track_{digest}.json")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--title", default="")
    parser.add_argument("--artist", default="")
    parser.add_argument("--album", default="")
    parser.add_argument("--duration", type=float, default=0.0)
    parser.add_argument("--cache-dir", default="")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()

    raw_title = (args.title or "").strip()
    raw_artist = (args.artist or "").strip()
    album = (args.album or "").strip()
    duration = max(0.0, float(args.duration or 0.0))

    if not raw_title or duration > 900.0 or NON_SONG_RE.search(raw_title):
        print(json.dumps({"found": False, "reason": "not_song"}, ensure_ascii=False))
        return

    pairs = split_artist_title(raw_title, raw_artist)
    if not pairs:
        print(json.dumps({"found": False, "reason": "empty_query"}, ensure_ascii=False))
        return

    cache_key = f"v2|{norm(pairs[0][0])}|{norm(pairs[0][1])}"
    c_file = ""
    if args.cache_dir:
        os.makedirs(args.cache_dir, exist_ok=True)
        c_file = cache_path_for(args.cache_dir, cache_key)
        if not args.force and os.path.isfile(c_file):
            try:
                with open(c_file, "r", encoding="utf-8") as f:
                    cached = json.load(f)
                if cached.get("found"):
                    print(json.dumps(cached, ensure_ascii=False))
                    return
                ts = float(cached.get("checkedAt") or 0)
                if time.time() - ts < CACHE_NEGATIVE_TTL:
                    print(json.dumps({"found": False, "reason": "cached_miss"}, ensure_ascii=False))
                    return
            except Exception:
                pass

    result = None
    netease_lrc = None
    for q_artist, q_title in pairs:
        ne = fetch_netease(q_artist, q_title, duration)
        if ne:
            if ne.get("wordSynced"):
                result = ne
                break
            if netease_lrc is None:
                netease_lrc = ne
    if not result:
        for q_artist, q_title in pairs:
            lr = fetch_lrclib(q_artist, q_title, album, duration)
            if lr:
                result = lr
                break
    if not result and netease_lrc:
        result = netease_lrc
    if not result:
        for q_artist, q_title in pairs:
            result = fetch_kugou(q_artist, q_title, duration)
            if result:
                break

    if result:
        result["checkedAt"] = int(time.time())
        if c_file:
            try:
                with open(c_file, "w", encoding="utf-8") as f:
                    json.dump(result, f, ensure_ascii=False)
            except Exception:
                pass
        print(json.dumps(result, ensure_ascii=False))
    else:
        miss = {"found": False, "checkedAt": int(time.time())}
        if c_file:
            try:
                with open(c_file, "w", encoding="utf-8") as f:
                    json.dump(miss, f, ensure_ascii=False)
            except Exception:
                pass
        print(json.dumps({"found": False, "reason": "not_found"}, ensure_ascii=False))


if __name__ == "__main__":
    main()

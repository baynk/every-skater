"""Count what Steam reviewers complain about in skateboarding games.

Uses Valve's documented keyless method
https://partner.steamgames.com/doc/webapi/IUserReviewsService (GetAppReviews).

    python3 -I research/steam_complaints.py fetch     # -> work/steam_reviews/*.jsonl (not in git)
    python3 -I research/steam_complaints.py count     # -> research/steam_counts.json
    python3 -I research/steam_complaints.py sample THEME GAME [N]   # read matches by hand

Limits, so nobody over-reads the numbers:
  * A keyword hit is a mention, not a verified complaint. Precision was checked by
    hand on samples (see complaints.md).
  * Only English Steam reviews. Console players, who are most of the THPS
    audience, are not here.
  * Short joke reviews dilute every share; `min_chars` drops them.
"""
import json
import os
import random
import re
import ssl
import sys
import time
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(os.path.dirname(HERE), "work", "steam_reviews")
OUT = os.path.join(HERE, "steam_counts.json")
API = "https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/"

GAMES = {
    "thps12": (2395210, "Tony Hawk's Pro Skater 1 + 2"),
    "thps34": (2545710, "Tony Hawk's Pro Skater 3 + 4"),
    "session": (861650, "Session: Skate Sim"),
    "skaterxl": (962730, "Skater XL"),
    "skate": (3354750, "skate."),
    "olliolliworld": (1190170, "OlliOlli World"),
}

# Patterns are deliberately about the moment-to-moment game. Each theme is a list of
# regexes, any of which counts once per review.
THEMES = {
    "bails": [r"\bbail(s|ed|ing)?\b(?! me out)(?! out)", r"\brag ?-?doll", r"\bwipe ?-?outs?\b",
              r"\bfall(s|ing)? (off|over|down)\b", r"\bfell off\b", r"\bget(ting|s)? (back )?up\b(?= (after|from))"],
    "landing": [r"\bland(ing|ings)\b", r"\bsketchy\b", r"\bland (sideways|backwards|it|the trick|tricks)\b"],
    "grinds": [r"\bgrind(s|ing|ed)? (system|physics|mechanic|on|a|the rail|rail|ledge|magnet|snap|lock|feel|are|is (broken|bad|terrible|janky|magnet))",
               r"\b(lock|snap|stick|magnet\w*|pop) (in ?to|onto|on to|on|into) (a |the )?(grind|rail|ledge)",
               r"\brails?\b.{0,40}\b(magnet|snap|stick|suck|stuck|lock)", r"\b(magnet\w*|snap\w*|suck\w*)\b.{0,40}\b(rails?|grinds?|ledges?)\b",
               r"\bgrinds?\b.{0,30}\b(broken|janky|magnet\w*|snap\w*|impossible|inconsistent|random)",
               r"\b(lock|get|getting|go|into|onto) (in ?to |on ?to )?a grind\b"],
    "manuals": [r"\bmanual(s|ing|led)?\b(?! (labou?r|save|transmission|ly|control|is in|for the))"],
    "combos_score": [r"\bcombos?\b", r"\bscor(e|es|ing)\b", r"\bmultiplier\b", r"\bpoints\b", r"\bspecial (meter|tricks?|moves?)\b", r"\bleaderboards?\b"],
    "air_vert": [r"\bvert\b", r"\bhalf ?-?pipes?\b", r"\bquarter ?-?pipes?\b", r"\bramps?\b", r"\bbowls?\b", r"\bfloat(y|s|ing|iness)\b", r"\bgravity\b",
                 r"\btransfers?\b", r"\bspine\b", r"\b(big|no|low|high) air\b", r"\blip ?-?tricks?\b"],
    "physics": [r"\bphysics?\b", r"\bjank(y|iness)?\b", r"\bmomentum\b"],
    "animation": [r"\banimat(ion|ions|ed|ing)\b", r"\bstiff\b", r"\brobotic\b", r"\bunnatural\b", r"\bfoot (slid|plac)", r"\bfeet\b"],
    "controls": [r"\bcontrols?\b", r"\binput (lag|delay|latency)\b", r"\b(unresponsive|responsiveness)\b", r"\bunintuitive\b", r"\bcontrol scheme\b", r"\bflick ?-?it\b", r"\bmis ?-?(read|input)"],
    "input_lag": [r"\binput[- ]?(lag|delay|latency)\b", r"\bunresponsive\b", r"\bdelay(ed)? input", r"\blatency\b", r"\binputs? (don'?t|doesn'?t|do not|never|not|isn'?t|aren'?t) (register|read|work|respond)", r"\b(not|never|doesn'?t|don'?t) regist"],
    "learning_wall": [r"\blearning curve\b", r"\bsteep\b", r"\btutorials?\b", r"\btoo (hard|difficult)\b", r"\bfrustrat(ing|ed|ion)\b"],
    "camera": [r"\bcamera\b", r"\bfov\b", r"\bfield of view\b"],
    "timer": [r"\btimers?\b", r"\btime ?-?limits?\b", r"\b(two|2)[- ]?min(ute)?s?[- ](timer|runs?|limit|time|session|mode|round|challenge)", r"\btimed\b"],
    "stuck_collision": [r"\bstuck\b", r"\bcollision\b", r"\binvisible (wall|barrier)", r"\bclip(s|ping|ped)? (through|into)", r"\bcurbs?\b", r"\bkerbs?\b", r"\bpebble", r"\bdead stop\b", r"\bhitbox"],
    "level_design": [r"\bmaps?\b", r"\blevels?\b", r"\blevel design\b", r"\b(empty|lifeless|dead|boring|bland) (world|city|map|open)"],
    "looks": [r"\bgraphics?\b", r"\bart ?-?style\b", r"\bugly\b", r"\bfortnite\b", r"\bmobile game\b", r"\bplastic\b", r"\bvisuals?\b", r"\blighting\b", r"\btextures?\b", r"\bsims?\b(?= (4|game|style|look))"],
    "tone": [r"\bcringe(y|worthy)?\b", r"\bsoul ?-?less\b", r"\bcorporate\b", r"\bdialog(ue)?s?\b", r"\bvoice (acting|lines?|actors?)\b", r"\bsani?ti[sz]ed\b", r"\bsterile\b", r"\bout of touch\b", r"\bhow do you do,? fellow kids\b", r"\bno soul\b", r"\bhr department\b"],
    "sound": [r"\bsounds?\b(?! (like|good|great|fun|cool|awesome|stupid|dumb))", r"\bsfx\b", r"\baudio\b", r"\bsound ?-?design\b"],
    "music": [r"\bmusic\b", r"\bsound ?-?tracks?\b", r"\bsongs?\b", r"\bost\b"],
    "performance": [r"\bfps\b", r"\bframe ?-?(rate|pacing|s|drops?)\b", r"\bstutter\w*", r"\boptimi[sz](ed|ation|e)\b", r"\bperformance\b", r"\bcrash(es|ed|ing)?\b", r"\blag(s|gy|ging)?\b"],
    "online_drm": [r"\balways ?-?online\b", r"\bonline ?-?only\b", r"\binternet connection\b", r"\bdrm\b", r"\bservers?\b", r"\boffline\b"],
    "monetisation": [r"\bmicro ?-?transactions?\b", r"\bmtx\b", r"\bloot ?-?boxes?\b", r"\bcash ?-?grab\b", r"\bmoneti[sz]\w+", r"\bbattle ?-?pass\b", r"\blive ?-?service\b", r"\bcosmetics?\b", r"\bdlc\b", r"\badverts?\b", r"\bads\b"],
    "challenges": [r"\bchallenges?\b", r"\bmissions?\b", r"\bobjectives?\b", r"\bgoals?\b", r"\bcollect(ibles?|ing|athon)\b", r"\bfetch\b"],
    "respawn": [r"\bre ?-?spawn", r"\bre ?-?start(s|ing|ed)?\b", r"\breset(s|ting)?\b", r"\bsession marker\b", r"\bload(ing)? (screens?|times?)\b"],
}
COMPILED = {t: [re.compile(p, re.I) for p in ps] for t, ps in THEMES.items()}


def match_themes(text):
    if not text:
        return set()
    return {t for t, ps in COMPILED.items() if any(p.search(text) for p in ps)}


def summarise(rows, min_minutes=0, min_chars=0):
    neg = [r for r in rows if not r["voted_up"] and (r.get("review") or "").strip()
           and r.get("playtime_at_review", 0) >= min_minutes
           and len(r["review"]) >= min_chars]
    themes = {t: 0 for t in THEMES}
    for r in neg:
        for t in match_themes(r["review"]):
            themes[t] += 1
    n = len(neg)
    return {"n_negative": n,
            "themes": {t: {"n": c, "share": (c / n if n else 0.0)} for t, c in themes.items()}}


def load(game, kind="neg"):
    path = os.path.join(CACHE, f"{game}_{kind}.jsonl")
    if not os.path.exists(path):
        return []
    with open(path, encoding="utf-8") as f:
        return [json.loads(line) for line in f]


def tls():
    """The python.org build on this Mac has no certificate bundle of its own; macOS ships one here."""
    bundle = "/etc/ssl/cert.pem"
    return ssl.create_default_context(cafile=bundle if os.path.exists(bundle) else None)


def fetch_one(appid, review_type, path, pause=1.5):
    """review_type 1 positive, 2 negative. Writes one JSON object per line. Resumable only by restart."""
    tmp = path + ".part"
    cursor, seen, n = "*", set(), 0
    with open(tmp, "w", encoding="utf-8") as f:
        while True:
            q = urllib.parse.urlencode({
                "appid": appid, "filter": 1, "review_type": review_type, "purchase_type": 1,
                "num_per_page": 100, "cursor": cursor, "filter_offtopic_activity": "false"})
            req = urllib.request.Request(API + "?" + q, headers={"User-Agent": "Mozilla/5.0 (research script)"})
            for attempt in range(6):
                try:
                    with urllib.request.urlopen(req, timeout=60, context=tls()) as resp:
                        d = json.load(resp).get("response", {})
                    break
                except Exception as e:  # 429 or a network blip: back off and try again
                    print("retry", attempt, e, flush=True)
                    time.sleep(20 * (attempt + 1))
            else:
                raise SystemExit(f"gave up on {appid} after {n}")
            rows = d.get("reviews", [])
            fresh = [r for r in rows if r["recommendationid"] not in seen]
            for r in fresh:
                seen.add(r["recommendationid"])
                a = r.get("author", {})
                f.write(json.dumps({
                    "id": r["recommendationid"], "steamid": a.get("steamid"),
                    "playtime_at_review": a.get("playtime_at_review", 0),
                    "review": r.get("review", ""), "t": r.get("timestamp_created"),
                    "voted_up": r.get("voted_up"), "votes_up": r.get("votes_up", 0)},
                    ensure_ascii=False) + "\n")
            n += len(fresh)
            nxt = d.get("cursor")
            if not fresh or not nxt or nxt == cursor:
                break
            cursor = nxt
            time.sleep(pause)
    os.replace(tmp, path)
    return n


def cmd_fetch(which=None):
    os.makedirs(CACHE, exist_ok=True)
    jobs = [(g, 2, "neg") for g in GAMES] + [(g, 1, "pos") for g in GAMES if g != "skate"]
    for g, rt, kind in jobs:
        if which and g not in which:
            continue
        path = os.path.join(CACHE, f"{g}_{kind}.jsonl")
        if os.path.exists(path):
            print("have", path, flush=True)
            continue
        n = fetch_one(GAMES[g][0], rt, path)
        print(g, kind, n, flush=True)


def cmd_count():
    out = {"fetched_files": {}, "games": {}}
    for g, (appid, name) in GAMES.items():
        rows = load(g)
        if not rows:
            continue
        out["fetched_files"][g] = len(rows)
        ts = [r["t"] for r in rows if r.get("t")]
        out["games"][g] = {
            "name": name, "appid": appid,
            "from": time.strftime("%Y-%m-%d", time.gmtime(min(ts))),
            "to": time.strftime("%Y-%m-%d", time.gmtime(max(ts))),
            "all": summarise(rows),
            "over_80_chars": summarise(rows, min_chars=80),
            "over_80_chars_and_5h": summarise(rows, min_chars=80, min_minutes=300),
        }
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1)
    gs = list(out["games"])
    for view in ("over_80_chars", "over_80_chars_and_5h"):
        print("\n==", view, "(share of negative English reviews that mention it)")
        print("theme".ljust(17) + "".join(g[:11].rjust(13) for g in gs))
        print("n".ljust(17) + "".join(str(out["games"][g][view]["n_negative"]).rjust(13) for g in gs))
        for t in THEMES:
            print(t.ljust(17) + "".join(f"{100*out['games'][g][view]['themes'][t]['share']:.1f}%".rjust(13) for g in gs))


def cmd_sample(theme, game, n=15, kind="neg", seed=1):
    rows = [r for r in load(game, kind) if theme in match_themes(r["review"]) and len(r["review"]) >= 40]
    random.Random(seed).shuffle(rows)
    print(len(rows), "matches")
    for r in rows[:int(n)]:
        d = time.strftime("%Y-%m-%d", time.gmtime(r["t"]))
        text = r["review"]
        m = next((p.search(text) for p in COMPILED[theme] if p.search(text)), None)
        a = max(0, m.start() - 220)
        snippet = re.sub(r"\s+", " ", text[a:m.end() + 220])
        print(f"- [{d}, {r['playtime_at_review']//60}h, up {r['votes_up']}] https://steamcommunity.com/profiles/{r['steamid']}/recommended/{GAMES[game][0]}/\n    ...{snippet}...")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "count"
    if cmd == "fetch":
        cmd_fetch(set(sys.argv[2:]) or None)
    elif cmd == "count":
        cmd_count()
    elif cmd == "sample":
        cmd_sample(*sys.argv[2:])
    else:
        raise SystemExit(__doc__)

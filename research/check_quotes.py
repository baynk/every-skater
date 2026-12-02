"""Check that every quotation in complaints.md appears word for word in a saved source.

Sources are the Steam reviews in work/steam_reviews/ and the page texts in
work/complaint_pages/ (both outside git, rebuilt by steam_complaints.py fetch and by
hand from the URLs in complaints.md).

    python3 -I research/check_quotes.py            # list anything not found
    python3 -I research/check_quotes.py --where    # also say where each one was found
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(HERE)
DOC = os.path.join(HERE, "complaints.md")
PAGES = os.path.join(ROOT, "work", "complaint_pages")
MIN_WORDS = 4


def norm(s):
    s = re.sub(r"\[/?[a-z0-9*]+(=[^\]]*)?\]", "", s or "", flags=re.I)
    s = s.translate(str.maketrans({"’": "'", "‘": "'", "“": '"', "”": '"', "–": "-", "—": "-", " ": " "}))
    s = s.replace("…", "...").replace("**", "").replace('"', "'")
    return re.sub(r"\s+", " ", s).strip().lower()


def quotes(md):
    out = []
    for line in re.sub(r"```.*?```", "", md, flags=re.S).split("\n"):
        line = re.sub(r"`[^`]*`", "", line)
        line = line.replace("“", '"').replace("”", '"')
        for m in re.finditer(r'"([^"]+)"', line):
            if len(m.group(1).split()) >= MIN_WORDS:
                out.append(m.group(1))
    return out


def parts(q):
    return [p.strip(" ,.;:") for p in re.split(r"\s*(?:\[?\.\.\.\]?|…)\s*", q) if p.strip(" ,.;:")]


def find(q, corpus):
    want = [norm(p) for p in parts(q)]
    for name, text in corpus.items():
        if all(w in text for w in want):
            return name
    return None


def load_corpus():
    import steam_complaints as sc
    corpus = {}
    for f in sorted(glob.glob(os.path.join(PAGES, "*.txt"))):
        with open(f, encoding="utf-8", errors="replace") as h:
            corpus["page " + os.path.basename(f)] = norm(h.read())
    for game in sc.GAMES:
        for kind in ("neg", "pos"):
            try:
                rows = sc.load(game, kind)
            except (OSError, KeyError):
                continue
            for r in rows:
                corpus[f"review {game} {r['steamid']}"] = norm(r["review"])
    return corpus


def main():
    with open(DOC, encoding="utf-8") as f:
        found = quotes(f.read())
    corpus = load_corpus()
    missing = 0
    for q in found:
        where = find(q, corpus)
        if where is None:
            missing += 1
            print("NOT FOUND:", q)
        elif "--where" in sys.argv:
            print("ok", where, "|", q[:80])
    print(f"{len(found)} quotations, {len(found) - missing} found word for word, {missing} not found")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())

"""The last words of an agent that writes no files (player, last critic), out of its own transcript, as they stand.

    python3 tools/critic/last_words.py TRANSCRIPT.jsonl OUT.md ["head line"]
"""
import json
import sys


def words(path):
    """The report handed back (the tool SubagentHandback, its longest string), or the last text of the assistant."""
    last_text, hand = "", ""
    for line in open(path):
        try:
            d = json.loads(line)
        except ValueError:
            continue
        m = d.get("message") or {}
        if m.get("role") != "assistant" or not isinstance(m.get("content"), list):
            continue
        for c in m["content"]:
            if c.get("type") == "text" and c["text"].strip():
                last_text = c["text"]
            if c.get("type") == "tool_use" and "Handback" in c.get("name", ""):
                s = [v for v in c["input"].values() if isinstance(v, str)]
                if s:
                    hand = max(s, key=len)
    return hand if len(hand) > 200 else last_text


if __name__ == "__main__":
    t = words(sys.argv[1])
    open(sys.argv[2], "w").write((sys.argv[3] + "\n\n" if len(sys.argv) > 3 else "") + t.rstrip() + "\n")
    print(len(t), "characters")

#!/usr/bin/env python3
"""Pictures of index.html in a browser without a window and without a network, light and dark, at several widths; and what can be measured there:
does anything stick out sideways, is every font there, can everything be read, how many pixels is the smallest letter.

  /Library/Frameworks/Python.framework/Versions/3.11/bin/python3 tools/deliver/look.py OUTDIR [--page ABS] [--widths 390,768,1440] [--no-pictures]

Needs playwright with its chromium (installed on this Mac). Ends with 1 if something is wrong.
"""
import argparse
import json
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
PROBE = """() => {
  const out = {wide: document.documentElement.scrollWidth, at: innerWidth, high: document.documentElement.scrollHeight, over: [], fonts: {}, small: 99, low: [], cut: []};
  const lum = c => { const f = x => { x /= 255; return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); }; return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2]); };
  const rgb = s => (s.match(/[\\d.]+/g) || []).map(Number);
  const page = rgb(getComputedStyle(document.body).backgroundColor);
  for (const e of document.querySelectorAll('body *')) {
    const r = e.getBoundingClientRect();
    if (r.width === 0 || e.closest('svg') && e.tagName !== 'svg') continue;
    if (r.right > innerWidth + 0.5 || r.left < -0.5) out.over.push(e.tagName + '.' + (e.className || '') + ' ' + Math.round(r.left) + '..' + Math.round(r.right) + ' ' + (e.textContent || '').trim().slice(0, 40));
    let own = '';
    for (const n of e.childNodes) if (n.nodeType === 3) own += n.textContent;
    if (!own.trim()) continue;
    const s = getComputedStyle(e);
    if (s.display === 'none' || s.visibility === 'hidden') continue;
    const px = parseFloat(s.fontSize);
    out.small = Math.min(out.small, px);
    const fam = s.fontFamily.split(',')[0].replace(/"/g, '');
    out.fonts[fam + ' ' + s.fontWeight] = (out.fonts[fam + ' ' + s.fontWeight] || 0) + own.trim().length;
    const c = rgb(s.color), a = lum(c), b = lum(page), k = (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
    if (k < 4.5) out.low.push(k.toFixed(2) + ' ' + e.tagName + ' ' + own.trim().slice(0, 40));
    if (e.scrollWidth > e.clientWidth + 1 && s.overflow !== 'visible') out.cut.push(e.tagName + ' ' + own.trim().slice(0, 40));
  }
  out.loaded = [...document.fonts].map(f => f.family.replace(/"/g, '') + ' ' + f.weight + ' ' + f.status);
  // a wheel's words stay inside their drawing
  for (const t of document.querySelectorAll('svg text')) {
    const r = t.getBoundingClientRect(), v = t.ownerSVGElement.getBoundingClientRect();
    if (r.left < v.left - 0.5 || r.right > v.right + 0.5 || r.top < v.top - 0.5 || r.bottom > v.bottom + 0.5) out.cut.push('svg ' + t.textContent);
  }
  return out;
}"""

ap = argparse.ArgumentParser()
ap.add_argument("out")
ap.add_argument("--page", default=str(ROOT / "index.html"))
ap.add_argument("--widths", default="390,768,1440")
ap.add_argument("--no-pictures", action="store_true")
a = ap.parse_args()
out = Path(a.out)
out.mkdir(parents=True, exist_ok=True)
bad, told = [], {}
with sync_playwright() as p:
    b = p.chromium.launch()
    asked = []
    for scheme in ("light", "dark"):
        for w in [int(x) for x in a.widths.split(",")]:
            h = 844 if w < 600 else 1024 if w < 1000 else 900
            c = b.new_context(viewport={"width": w, "height": h}, color_scheme=scheme, offline=True, device_scale_factor=1)
            g = c.new_page()
            g.on("request", lambda r: asked.append(r.url) if not r.url.startswith(("file:", "data:")) else None)
            g.on("pageerror", lambda e: bad.append("error: %s" % e))
            g.on("console", lambda m: bad.append("console: %s" % m.text) if m.type == "error" else None)
            g.goto("file://" + a.page)
            g.evaluate("document.fonts.ready.then(() => 1)")
            r = g.evaluate(PROBE)
            told["%s %d" % (scheme, w)] = r
            name = "%s %d" % (scheme, w)
            if r["wide"] > r["at"]:
                bad.append("%s: the page is %d wide" % (name, r["wide"]))
            for k in ("over", "low", "cut"):
                bad += ["%s: %s: %s" % (name, k, x) for x in r[k][:8]]
            bad += ["%s: font %s" % (name, f) for f in r["loaded"] if not f.endswith(" loaded")]
            bad += ["%s: set in %s" % (name, f) for f in r["fonts"] if not f.startswith("DINish")]
            if r["small"] < 14:
                bad.append("%s: letters of %.1f px" % (name, r["small"]))
            v = g.evaluate("(() => { const v = document.querySelector('video'); return {w: v.videoWidth, d: v.duration, e: v.error && v.error.message, s: v.networkState, r: v.readyState}; })()")
            told[name]["video"] = v
            if not a.no_pictures:
                g.screenshot(path=str(out / ("%s_%d_top.png" % (scheme, w))))
                n = 0
                y = 0
                while y < r["high"]:
                    g.screenshot(path=str(out / ("%s_%d_%02d.jpg" % (scheme, w, n))), clip={"x": 0, "y": y, "width": w, "height": min(1800 if w < 600 else 1500, r["high"] - y)}, full_page=True, type="jpeg", quality=80)
                    y += 1800 if w < 600 else 1500
                    n += 1
            c.close()
    b.close()
    bad += ["asked for %s" % u for u in sorted(set(asked))]
(out / "told.json").write_text(json.dumps(told, indent=1))
for k, r in told.items():
    print("%s: %d by %d, smallest letters %.1f px, video %s" % (k, r["wide"], r["high"], r["small"], r["video"]))
print("fonts:", sorted({f for r in told.values() for f in r["fonts"]}))
print("\n".join(bad) if bad else "nothing wrong")
sys.exit(1 if bad else 0)

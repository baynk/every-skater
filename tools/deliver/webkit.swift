// Pictures of a page in Safari's engine, without a window on the screen (works with nobody logged in, too).
//   swiftc -O tools/deliver/webkit.swift -o work/ui/page/webkit
//   work/ui/page/webkit PAGE.html OUTPREFIX WIDTH HEIGHT light|dark          ->  OUTPREFIX_00.png, _01.png ... one below the other
// Says how wide the page is (nothing may stick out sideways), whether its type is there, and what is known of the film.
import Cocoa
import WebKit

let a = CommandLine.arguments
let wide = Double(a[3])!, high = Double(a[4])!

class D: NSObject, WKNavigationDelegate {
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        // (it reads of a film only what it is asked for: the film is asked to say how long it is)
        w.evaluateJavaScript("var v = document.querySelector('video'); if (v) { v.preload = 'auto'; v.load(); }") { _, _ in }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) { self.ask(w) }
    }
    func ask(_ w: WKWebView) {
        let js = """
        (() => { const out = []; for (const e of document.querySelectorAll('body *')) { const r = e.getBoundingClientRect(); if (r.width && !e.closest('svg') && (r.right > document.documentElement.clientWidth + 0.5 || r.left < -0.5)) out.push(e.tagName + ' ' + Math.round(r.left) + '..' + Math.round(r.right)); }
          const v = document.querySelector('video');
          return JSON.stringify({wide: document.documentElement.scrollWidth, at: document.documentElement.clientWidth, high: document.documentElement.scrollHeight, over: out.slice(0, 8),
            fonts: [...document.fonts].map(f => f.family.replace(/"/g, '') + ' ' + f.weight + ' ' + f.status), dark: matchMedia('(prefers-color-scheme: dark)').matches,
            film: v && {wide: v.videoWidth, seconds: v.duration, ready: v.readyState, network: v.networkState, error: v.error && (v.error.code + ' ' + v.error.message)}}); })()
        """
        w.evaluateJavaScript(js) { r, e in
            print(r ?? "?", e ?? "")
            let d = (try? JSONSerialization.jsonObject(with: ((r as? String) ?? "{}").data(using: .utf8)!)) as? [String: Any]
            self.take(w, 0, (d?["high"] as? Double) ?? high, 0)
        }
    }
    func take(_ w: WKWebView, _ y: Double, _ all: Double, _ n: Int) {
        if y >= all { exit(0) }
        w.evaluateJavaScript("window.scrollTo(0, \(y))") { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                w.takeSnapshot(with: WKSnapshotConfiguration()) { im, err in
                    if let im = im, let t = im.tiffRepresentation, let b = NSBitmapImageRep(data: t), let p = b.representation(using: .png, properties: [:]) {
                        try? p.write(to: URL(fileURLWithPath: a[2] + String(format: "_%02d.png", n)))
                    } else { print("no picture", err ?? ""); exit(1) }
                    self.take(w, y + high, all, n + 1)
                }
            }
        }
    }
    func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { print("failed", e); exit(1) }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let v = WKWebView(frame: NSRect(x: 0, y: 0, width: wide, height: high))
v.appearance = NSAppearance(named: a.count > 5 && a[5] == "dark" ? .darkAqua : .aqua)
let d = D()
v.navigationDelegate = d
let u = URL(fileURLWithPath: a[1])
v.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
DispatchQueue.main.asyncAfter(deadline: .now() + 110.0) { print("no answer"); exit(2) }
app.run()

// Words that can be read in pictures, with this Mac's own recogniser (Vision; nothing leaves the Mac): words.swift IMAGE ... (swiftc -O words.swift -o words)
// One line a picture: path, then for each word that is read: x y w h (shares of the picture, from the top left) height in pixels, confidence, "text".
import AppKit
import Foundation
import Vision

func read(_ path: String) -> String {
    guard let im = NSImage(contentsOfFile: path), let cg = im.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return path + " -" }
    let r = VNRecognizeTextRequest()
    r.recognitionLevel = .accurate
    r.usesLanguageCorrection = false
    r.minimumTextHeight = 0.012
    try? VNImageRequestHandler(cgImage: cg, options: [:]).perform([r])
    var out = path
    for o in (r.results ?? []) {
        guard let c = o.topCandidates(1).first else { continue }
        let b = o.boundingBox
        out += String(format: " | %.4f %.4f %.4f %.4f %d %.2f %@", b.minX, 1.0 - b.maxY, b.width, b.height, Int(b.height * Double(cg.height)), c.confidence, c.string)
    }
    return out
}
for p in CommandLine.arguments.dropFirst() { print(read(p)) }

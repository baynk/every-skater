// Can the Mac's own player (and with it Safari and QuickTime) play a film? Works with nobody logged in, where a browser's player does not.
//   swiftc -O tools/deliver/playable.swift -o work/ui/page/playable && work/ui/page/playable FILM.mp4
import AVFoundation
let a = CommandLine.arguments
let s = DispatchSemaphore(value: 0)
for p in a.dropFirst() {
    let x = AVURLAsset(url: URL(fileURLWithPath: p))
    Task {
        do {
            let (play, secs, tracks) = try await x.load(.isPlayable, .duration, .tracks)
            print(p, "playable", play, secs.seconds, tracks.map { "\($0.mediaType.rawValue)" })
            let g = AVAssetImageGenerator(asset: x)
            let im = try await g.image(at: CMTime(seconds: min(5.0, secs.seconds / 2), preferredTimescale: 600))
            print("  picture", im.image.width, im.image.height)
        } catch { print(p, "error", error) }
        s.signal()
    }
    s.wait()
}

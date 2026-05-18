import AVFoundation
import Foundation

protocol AudioPlaying {
    func play(url: URL) async throws
}

final class AVAudioPlayerService: NSObject, AudioPlaying, AVAudioPlayerDelegate {
    private var player: AVPlayer?
    private let logger: Logging

    init(logger: Logging) {
        self.logger = logger
    }

    func play(url: URL) async throws {
        logger.log("Playing pronunciation: \(url.absoluteString)")
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        player?.play()
    }
}

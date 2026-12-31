import AVFoundation
import Foundation
import MediaPlayer

@MainActor
class AudioMetadataManager {
    static let shared = AudioMetadataManager()
    private init() {}

    func extractMetadata(from url: URL) async -> (title: String?, artist: String?, album: String?, duration: TimeInterval?, flacArtwork: UIImage?) {
        let asset = AVURLAsset(url: url)
        var title: String?
        var artist: String?
        var album: String?
        var duration: TimeInterval?

        do {
            async let durationTask = asset.load(.duration)
            async let metadataTask = asset.load(.commonMetadata)
            let loadedDuration = try await durationTask
            let items = try await metadataTask
            if loadedDuration.isValid, loadedDuration.seconds.isFinite, loadedDuration.seconds > 0 {
                duration = loadedDuration.seconds
            }

            for item in items {
                guard let key = item.commonKey else { continue }
                switch key {
                case .title: title = item.stringValue
                case .artist: artist = item.stringValue
                case .albumName: album = item.stringValue
                default: break
                }
            }
        } catch {
            let seconds = CMTimeGetSeconds(asset.duration)
            if seconds.isFinite && seconds > 0 { duration = seconds }
        }

        if title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false {
            title = url.deletingPathExtension().lastPathComponent
        }

        return (title, artist, album, duration, nil)
    }

    func extractArtwork(from url: URL, flacArtwork: UIImage? = nil) async -> UIImage? {
        if let flacArtwork { return flacArtwork }
        let asset = AVURLAsset(url: url)
        guard let items = try? await asset.load(.commonMetadata) else { return nil }

        for item in items {
            if let data = item.dataValue, let image = UIImage(data: data) {
                return image
            }
            if let value = item.value as? Data, let image = UIImage(data: value) {
                return image
            }
        }
        return nil
    }

    func configureBackgroundPlayback() async {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("⚠️ 音频会话配置失败: \(error.localizedDescription)")
        }
    }

    func updateNowPlayingInfo(
        title: String,
        artist: String?,
        album: String?,
        duration: TimeInterval,
        currentTime: TimeInterval,
        isPlaying: Bool,
        artwork: UIImage? = nil,
        rate: Float = 1
    ) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: artist ?? "未知艺术家",
            MPMediaItemPropertyAlbumTitle: album ?? "未知专辑",
            MPMediaItemPropertyPlaybackDuration: duration.isFinite ? duration : 0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? rate : 0
        ]

        if let artwork {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artwork.size) { _ in artwork }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

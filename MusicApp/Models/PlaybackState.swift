import Foundation

struct PlaybackState: Codable {
    var currentAudioURL: URL?
    var queueURLs: [URL]
    var currentTime: TimeInterval
    var isPlaying: Bool
    var isShuffleMode: Bool
    var repeatMode: Int
    var engineRaw: String
    var rate: Float
    var updatedAt: Date

    init(
        currentAudioURL: URL? = nil,
        queueURLs: [URL] = [],
        currentTime: TimeInterval = 0,
        isPlaying: Bool = false,
        isShuffleMode: Bool = false,
        repeatMode: Int = 1,
        engineRaw: String = "A",
        rate: Float = 1,
        updatedAt: Date = Date()
    ) {
        self.currentAudioURL = currentAudioURL
        self.queueURLs = queueURLs
        self.currentTime = currentTime
        self.isPlaying = isPlaying
        self.isShuffleMode = isShuffleMode
        self.repeatMode = repeatMode
        self.engineRaw = engineRaw
        self.rate = rate
        self.updatedAt = updatedAt
    }
}

import AVFoundation
import Foundation

protocol PlaybackEngineDelegate: AnyObject {
    func engineTimeChanged(_ engine: PlaybackEngine, time: TimeInterval, duration: TimeInterval?)
    func enginePlayingStateChanged(_ engine: PlaybackEngine, isPlaying: Bool)
    func engineDidFinishPlaying(_ engine: PlaybackEngine)
    func engineDidFail(_ engine: PlaybackEngine, message: String)
}

protocol PlaybackEngine: AnyObject {
    var currentURL: URL? { get }
    var duration: TimeInterval? { get }
    var currentTime: TimeInterval { get }
    var isPlaying: Bool { get }
    var rate: Float { get set }

    func load(url: URL, at time: TimeInterval, autoplay: Bool)
    func play()
    func pause()
    func seek(_ time: TimeInterval)
    func stop()
}

final class AVPlayerEngine: NSObject, PlaybackEngine {
    weak var delegate: PlaybackEngineDelegate?
    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var durationObserver: NSKeyValueObservation?
    private(set) var currentURL: URL?
    var rate: Float = 1

    var duration: TimeInterval? {
        guard let duration = player?.currentItem?.duration,
              duration.isValid,
              duration.seconds.isFinite,
              duration.seconds > 0 else { return nil }
        return duration.seconds
    }

    var currentTime: TimeInterval {
        let time = player?.currentTime().seconds ?? 0
        return time.isFinite ? max(0, time) : 0
    }

    var isPlaying: Bool { player?.timeControlStatus == .playing }

    func load(url: URL, at time: TimeInterval, autoplay: Bool) {
        cleanup()
        currentURL = url

        let item = AVPlayerItem(asset: AVURLAsset(url: url))
        let player = AVPlayer(playerItem: item)
        player.rate = rate
        self.player = player

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 60000),
            queue: .main
        ) { [weak self] _ in
            self?.notifyTime()
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.delegate?.engineDidFinishPlaying(self)
        }

        durationObserver = item.observe(\.duration, options: [.new]) { [weak self] _, _ in
            self?.notifyTime()
        }

        if time > 0.1 {
            player.seek(to: CMTime(seconds: time, preferredTimescale: 60000), toleranceBefore: .zero, toleranceAfter: .zero)
        }
        if autoplay { player.play() }
        notifyTime()
    }

    func play() {
        player?.rate = rate
        player?.play()
        delegate?.enginePlayingStateChanged(self, isPlaying: true)
    }

    func pause() {
        player?.pause()
        delegate?.enginePlayingStateChanged(self, isPlaying: false)
    }

    func seek(_ time: TimeInterval) {
        player?.seek(to: CMTime(seconds: max(0, time), preferredTimescale: 60000), toleranceBefore: .zero, toleranceAfter: .zero)
        notifyTime()
    }

    func stop() {
        cleanup()
        currentURL = nil
    }

    private func notifyTime() {
        delegate?.engineTimeChanged(self, time: currentTime, duration: duration)
    }

    private func cleanup() {
        if let timeObserver, let player { player.removePeriodicTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        durationObserver?.invalidate()
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        timeObserver = nil
        endObserver = nil
        durationObserver = nil
    }

    deinit { cleanup() }
}

final class AVAudioPlayerEngine: NSObject, PlaybackEngine, AVAudioPlayerDelegate {
    weak var delegate: PlaybackEngineDelegate?
    private var audioPlayer: AVAudioPlayer?
    private var timer: Timer?
    private(set) var currentURL: URL?
    var rate: Float = 1

    var duration: TimeInterval? {
        guard let duration = audioPlayer?.duration, duration.isFinite, duration > 0 else { return nil }
        return duration
    }

    var currentTime: TimeInterval {
        let time = audioPlayer?.currentTime ?? 0
        return time.isFinite ? max(0, time) : 0
    }

    var isPlaying: Bool { audioPlayer?.isPlaying ?? false }

    func load(url: URL, at time: TimeInterval, autoplay: Bool) {
        cleanup()
        currentURL = url

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.enableRate = true
            player.rate = rate
            player.currentTime = max(0, time)
            player.prepareToPlay()
            audioPlayer = player
            if autoplay {
                player.play()
                startTimer()
            }
            notifyTime()
        } catch {
            delegate?.engineDidFail(self, message: "播放器 B 无法解码该文件：\(error.localizedDescription)")
        }
    }

    func play() {
        guard audioPlayer?.play() == true else { return }
        startTimer()
        delegate?.enginePlayingStateChanged(self, isPlaying: true)
    }

    func pause() {
        audioPlayer?.pause()
        stopTimer()
        delegate?.enginePlayingStateChanged(self, isPlaying: false)
    }

    func seek(_ time: TimeInterval) {
        audioPlayer?.currentTime = max(0, time)
        notifyTime()
    }

    func stop() {
        cleanup()
        currentURL = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        stopTimer()
        if flag {
            delegate?.engineDidFinishPlaying(self)
        } else {
            delegate?.engineDidFail(self, message: "播放器 B 播放失败，文件可能损坏或编码不受支持。")
        }
    }

    private func startTimer() {
        stopTimer()
        let timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.notifyTime()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func notifyTime() {
        delegate?.engineTimeChanged(self, time: currentTime, duration: duration)
    }

    private func cleanup() {
        stopTimer()
        audioPlayer?.stop()
        audioPlayer = nil
    }

    deinit { cleanup() }
}

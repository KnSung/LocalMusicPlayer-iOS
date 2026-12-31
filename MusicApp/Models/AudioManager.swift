import AVFoundation
import Combine
import Foundation
import MediaPlayer

enum RepeatMode: Int, CaseIterable {
    case off = 0
    case all = 1
    case one = 2

    var title: String {
        switch self {
        case .off: return "不循环"
        case .all: return "列表循环"
        case .one: return "单曲循环"
        }
    }
}

enum EngineKind: String, CaseIterable, Identifiable {
    case playerA = "A"
    case playerB = "B"

    var id: String { rawValue }
    var title: String {
        self == .playerA ? "播放器 A · AVPlayer" : "播放器 B · AVAudioPlayer"
    }
}

enum LibraryBrowseMode: String, CaseIterable, Identifiable {
    case songs, artists, albums, folders
    var id: String { rawValue }
    var title: String {
        switch self {
        case .songs: return "歌曲"
        case .artists: return "艺术家"
        case .albums: return "专辑"
        case .folders: return "文件夹"
        }
    }
}

enum LibrarySortOption: String, CaseIterable, Identifiable {
    case name, duration
    var id: String { rawValue }
    var title: String { self == .name ? "名称" : "时长" }
}

struct LibraryGroup: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let songs: [AudioFile]
}

@MainActor
final class AudioManager: NSObject, ObservableObject, PlaybackEngineDelegate {
    static let shared = AudioManager()

    @Published var audioFiles: [AudioFile] = []
    @Published var queue: [AudioFile] = []
    @Published var currentAudio: AudioFile?
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var isShuffleMode = false
    @Published var repeatMode: RepeatMode = .all
    @Published var engineKind: EngineKind = .playerA
    @Published var rate: Float = 1
    @Published var sleepRemaining: TimeInterval?
    @Published var isScanning = false
    @Published var scanMessage = "尚未扫描"
    @Published var skippedCount = 0
    @Published var errorMessage: String?
    @Published var searchText = ""
    @Published var browseMode: LibraryBrowseMode = .songs
    @Published var sortOption: LibrarySortOption = .name

    var currentIndex: Int? {
        guard let currentAudio else { return nil }
        return queue.firstIndex(of: currentAudio)
    }

    var documentsPath: String { MusicFileManager.shared.documentsDirectory.path }
    var musicPath: String { MusicFileManager.shared.musicDirectory.path }

    private var engine: PlaybackEngine?
    private var progressTimer: Timer?
    private var sleepTimer: Timer?
    private var sleepDeadline: Date?
    private var lastSave = Date.distantPast
    private var didRestore = false

    private override init() {
        super.init()
        configureAudioSession()
        setupRemoteCommands()
        startProgressTimer()
        loadPreferences()
        Task { await refreshAudioFiles() }
    }

    // MARK: - Library scanning and import

    func refreshAudioFiles() async {
        isScanning = true
        scanMessage = "正在扫描…"
        defer { isScanning = false }

        let result = MusicFileManager.shared.scanDetailed()
        var files: [AudioFile] = []
        for url in result.urls {
            files.append(await AudioFile.create(from: url))
        }

        audioFiles = files
        skippedCount = result.skipped.count
        if files.isEmpty {
            scanMessage = "未找到支持的音频文件"
        } else if result.skipped.isEmpty {
            scanMessage = "扫描完成：\(files.count) 首"
        } else {
            scanMessage = "扫描完成：\(files.count) 首；已跳过 \(result.skipped.count) 个不支持的音频文件"
        }
        restorePlaybackIfNeeded()
    }

    func loadAudioFiles() async { await refreshAudioFiles() }

    func importIncomingURL(_ url: URL) async {
        let destination = MusicFileManager.shared.importFile(from: url)
        if destination == nil {
            errorMessage = "文件导入失败，请确认已允许访问该文件。"
            return
        }
        await refreshAudioFiles()
        scanMessage = "已导入到 Music 文件夹：\(url.lastPathComponent)"
    }

    var filteredSongs: [AudioFile] {
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = audioFiles.filter { song in
            guard !keyword.isEmpty else { return true }
            return song.displayTitle.lowercased().contains(keyword)
                || song.displayArtist.lowercased().contains(keyword)
                || song.displayAlbum.lowercased().contains(keyword)
                || song.folderName.lowercased().contains(keyword)
        }
        return sortedSongs(filtered)
    }

    var groups: [LibraryGroup] {
        let songs = filteredSongs
        switch browseMode {
        case .songs:
            return [LibraryGroup(id: "all", title: "全部歌曲", subtitle: "\(songs.count) 首", songs: songs)]
        case .artists:
            return grouped(songs, key: { $0.displayArtist }, title: { $0.displayArtist })
        case .albums:
            return grouped(songs, key: { $0.displayAlbum }, title: { $0.displayAlbum })
        case .folders:
            return grouped(songs, key: { $0.folderName }, title: { $0.folderName })
        }
    }

    private func grouped(_ songs: [AudioFile], key: (AudioFile) -> String, title: (String) -> String) -> [LibraryGroup] {
        var dict: [String: [AudioFile]] = [:]
        for song in songs { dict[key(song), default: []].append(song) }
        return dict.keys.sorted(localized: true).map { name in
            let items = sortedSongs(dict[name] ?? [])
            return LibraryGroup(
                id: name,
                title: title(name),
                subtitle: "\(items.count) 首",
                songs: items
            )
        }
    }

    private func sortedSongs(_ songs: [AudioFile]) -> [AudioFile] {
        switch sortOption {
        case .name:
            return songs.sorted { $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending }
        case .duration:
            return songs.sorted { ($0.duration ?? 0) > ($1.duration ?? 0) }
        }
    }

    // MARK: - Playback

    func play(_ audio: AudioFile, in songs: [AudioFile]? = nil) {
        if let songs {
            queue = songs
        } else if queue.isEmpty || !queue.contains(audio) {
            queue = audioFiles
        }

        guard let index = queue.firstIndex(of: audio) else { return }
        if currentAudio?.url == audio.url {
            if !isPlaying { play() }
            return
        }
        playIndex(index, autoplay: true, at: 0)
    }

    func play(songs: [AudioFile], index: Int) {
        guard songs.indices.contains(index) else { return }
        queue = songs
        playIndex(index, autoplay: true, at: 0)
    }

    func togglePlayPause() {
        if currentAudio == nil {
            if !queue.isEmpty { playIndex(0, autoplay: true) }
            return
        }
        if isPlaying { pause() } else { play() }
    }

    func play() {
        guard currentAudio != nil else { return }
        if engine == nil {
            loadEngine(at: currentTime, autoplay: true)
        } else {
            engine?.play()
        }
        isPlaying = true
        updateNowPlaying()
    }

    func pause() {
        engine?.pause()
        isPlaying = false
        updateNowPlaying()
        persistPlaybackState()
    }

    func seek(to time: TimeInterval) {
        let maxDuration = duration > 0 && duration.isFinite ? duration : time
        let clamped = max(0, min(time, maxDuration))
        currentTime = clamped
        engine?.seek(clamped)
        updateNowPlaying()
    }

    func playNext() {
        guard !queue.isEmpty else { return }
        if isShuffleMode {
            advanceRandom()
        } else if let currentIndex {
            playIndex((currentIndex + 1) % queue.count, autoplay: true)
        }
    }

    func playPrevious() {
        guard !queue.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        guard let currentIndex else { return }
        playIndex((currentIndex - 1 + queue.count) % queue.count, autoplay: true)
    }

    func cyclePlayMode() {
        if isShuffleMode {
            isShuffleMode = false
            repeatMode = .all
        } else if repeatMode == .one {
            repeatMode = .all
            isShuffleMode = true
        } else {
            repeatMode = .one
        }
        persistPlaybackState()
    }

    func toggleShuffleMode() {
        isShuffleMode.toggle()
        persistPlaybackState()
    }

    func toggleRepeatMode() {
        repeatMode = RepeatMode(rawValue: (repeatMode.rawValue + 1) % 3) ?? .all
        persistPlaybackState()
    }

    func setRate(_ newRate: Float) {
        rate = newRate
        engine?.rate = newRate
        updateNowPlaying()
        persistPlaybackState()
    }

    func switchEngine(to kind: EngineKind) {
        guard kind != engineKind, let currentAudio else {
            engineKind = kind
            return
        }
        if currentAudio.isOnline && kind == .playerB {
            errorMessage = "在线试听仅支持播放器 A（AVPlayer）；本地文件可切换到播放器 B。"
            return
        }

        let wasPlaying = isPlaying
        let preservedTime = currentTime
        engineKind = kind
        loadEngine(at: preservedTime, autoplay: wasPlaying)
        persistPlaybackState()
    }

    // MARK: - Queue

    func moveQueue(from source: IndexSet, to destination: Int) {
        queue.move(fromOffsets: source, toOffset: destination)
        persistPlaybackState()
    }

    func removeFromQueue(at offsets: IndexSet) {
        guard !offsets.isEmpty else { return }
        let removedCurrentIndex = currentIndex.flatMap { offsets.contains($0) ? $0 : nil }
        let wasPlaying = isPlaying
        queue.remove(atOffsets: offsets)

        if let removedIndex = removedCurrentIndex {
            if queue.isEmpty {
                stopPlayback()
            } else {
                let nextIndex = min(removedIndex, queue.count - 1)
                playIndex(nextIndex, autoplay: wasPlaying, at: 0)
            }
        }
        // 未删除当前歌曲时，currentIndex 由 currentAudio 与新队列自动重算。
        persistPlaybackState()
    }

    func clearQueue() {
        stopPlayback()
        queue = []
        currentAudio = nil
        currentTime = 0
        duration = 0
        persistPlaybackState()
    }

    func enqueue(_ audio: AudioFile, playIfIdle: Bool = true) {
        if !queue.contains(audio) { queue.append(audio) }
        if playIfIdle && currentAudio == nil { play(audio) }
    }

    func playOnline(_ audio: AudioFile) {
        if !queue.contains(audio) { queue.append(audio) }
        play(audio, in: queue)
    }

    // MARK: - Sleep timer

    func setSleep(minutes: Int?) {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepDeadline = nil
        sleepRemaining = nil
        guard let minutes, minutes > 0 else { return }

        sleepDeadline = Date().addingTimeInterval(Double(minutes) * 60)
        let timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickSleep() }
        }
        RunLoop.main.add(timer, forMode: .common)
        sleepTimer = timer
    }

    private func tickSleep() {
        guard let deadline = sleepDeadline else { return }
        let remaining = deadline.timeIntervalSinceNow
        if remaining <= 0 {
            pause()
            setSleep(minutes: nil)
        } else {
            sleepRemaining = remaining
        }
    }

    // MARK: - Memory

    func persistPlaybackState() {
        let state = PlaybackState(
            currentAudioURL: currentAudio?.url,
            queueURLs: queue.map(\.url),
            currentTime: currentTime,
            isPlaying: isPlaying,
            isShuffleMode: isShuffleMode,
            repeatMode: repeatMode.rawValue,
            engineRaw: engineKind.rawValue,
            rate: rate
        )
        PlaybackStateManager.shared.savePlaybackState(state)
    }

    func clearPlaybackMemory() {
        PlaybackStateManager.shared.clear()
        scanMessage = "已清除播放位置记忆"
    }

    private func restorePlaybackIfNeeded() {
        guard !didRestore, let state = PlaybackStateManager.shared.loadPlaybackState(), !state.queueURLs.isEmpty else { return }
        didRestore = true

        let byURL = Dictionary(uniqueKeysWithValues: audioFiles.map { ($0.url, $0) })
        let restored = state.queueURLs.compactMap { byURL[$0] }
        guard !restored.isEmpty else { return }

        queue = restored
        currentAudio = restored.first { $0.url == state.currentAudioURL } ?? restored.first
        currentTime = max(0, state.currentTime)
        duration = currentAudio?.duration ?? 0
        rate = state.rate > 0 ? state.rate : 1
        isShuffleMode = state.isShuffleMode
        repeatMode = RepeatMode(rawValue: state.repeatMode) ?? .all
        engineKind = EngineKind(rawValue: state.engineRaw) ?? .playerA
        isPlaying = false
        loadEngine(at: currentTime, autoplay: false)
    }

    // MARK: - Engine internals

    private func playIndex(_ index: Int, autoplay: Bool, at time: TimeInterval) {
        guard queue.indices.contains(index) else { return }
        currentAudio = queue[index]
        currentTime = time
        duration = currentAudio?.duration ?? 0
        errorMessage = nil
        loadEngine(at: time, autoplay: autoplay)
        persistPlaybackState()
    }

    private func loadEngine(at time: TimeInterval, autoplay: Bool) {
        guard let audio = currentAudio else {
            engine?.stop()
            engine = nil
            return
        }

        if audio.isOnline && engineKind == .playerB {
            engineKind = .playerA
            errorMessage = "在线试听仅支持播放器 A（AVPlayer）。"
        }

        engine?.stop()
        let nextEngine: PlaybackEngine = engineKind == .playerA ? AVPlayerEngine() : AVAudioPlayerEngine()
        nextEngine.delegate = self
        nextEngine.rate = rate
        engine = nextEngine
        nextEngine.load(url: audio.url, at: time, autoplay: autoplay)
        isPlaying = autoplay
        updateNowPlaying()
    }

    private func stopPlayback() {
        engine?.stop()
        engine = nil
        isPlaying = false
        updateNowPlaying()
    }

    private func advanceRandom() {
        guard queue.count > 1 else {
            playIndex(currentIndex ?? 0, autoplay: true, at: 0)
            return
        }
        var next = currentIndex ?? 0
        while next == currentIndex { next = Int.random(in: 0..<queue.count) }
        playIndex(next, autoplay: true, at: 0)
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        let timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickProgress() }
        }
        RunLoop.main.add(timer, forMode: .common)
        progressTimer = timer
    }

    private func tickProgress() {
        guard let engine else { return }
        let time = engine.currentTime
        if time.isFinite { currentTime = time }
        if let duration = engine.duration, duration > 0 { self.duration = duration }
        let playing = engine.isPlaying
        if playing != isPlaying {
            isPlaying = playing
            updateNowPlaying()
        }
        if Date().timeIntervalSince(lastSave) > 5 {
            lastSave = Date()
            persistPlaybackState()
        }
    }

    func engineTimeChanged(_ engine: PlaybackEngine, time: TimeInterval, duration: TimeInterval?) {
        currentTime = time
        if let duration, duration > 0 { self.duration = duration }
        if engine.isPlaying != isPlaying {
            isPlaying = engine.isPlaying
            updateNowPlaying()
        }
    }

    func enginePlayingStateChanged(_ engine: PlaybackEngine, isPlaying: Bool) {
        self.isPlaying = isPlaying
        updateNowPlaying()
    }

    func engineDidFinishPlaying(_ engine: PlaybackEngine) {
        if isShuffleMode {
            advanceRandom()
        } else if repeatMode == .one {
            seek(to: 0)
            play()
        } else if repeatMode == .all {
            playNext()
        } else {
            isPlaying = false
            updateNowPlaying()
        }
    }

    func engineDidFail(_ engine: PlaybackEngine, message: String) {
        errorMessage = message
        isPlaying = false
        updateNowPlaying()
    }

    // MARK: - Audio session, lock screen, remote commands

    private func configureAudioSession() {
        Task { await AudioMetadataManager.shared.configureBackgroundPlayback() }
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.play() }
            return .success
        }
        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.playNext() }
            return .success
        }
        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.playPrevious() }
            return .success
        }
        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { self?.seek(to: event.positionTime) }
            return .success
        }
        center.changePlaybackRateCommand.isEnabled = true
        center.changePlaybackRateCommand.supportedRates = [0.5, 0.75, 1, 1.25, 1.5, 2].map { NSNumber(value: $0) }
        center.changePlaybackRateCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackRateCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { self?.setRate(event.playbackRate) }
            return .success
        }
    }

    func updateNowPlaying() {
        guard let audio = currentAudio else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        AudioMetadataManager.shared.updateNowPlayingInfo(
            title: audio.displayTitle,
            artist: audio.artist,
            album: audio.album,
            duration: duration,
            currentTime: currentTime,
            isPlaying: isPlaying,
            artwork: audio.artwork,
            rate: rate
        )
    }

    private func loadPreferences() {
        let state = PlaybackStateManager.shared.loadPlaybackState()
        rate = state?.rate ?? 1
        engineKind = EngineKind(rawValue: state?.engineRaw ?? "") ?? .playerA
        isShuffleMode = state?.isShuffleMode ?? false
        repeatMode = RepeatMode(rawValue: state?.repeatMode ?? 1) ?? .all
    }

    deinit {
        progressTimer?.invalidate()
        sleepTimer?.invalidate()
        engine?.stop()
    }
}

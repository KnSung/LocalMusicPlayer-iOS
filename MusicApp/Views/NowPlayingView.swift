import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var audioManager: AudioManager
    @Environment(\.dismiss) private var dismiss
    @State private var isDragging = false
    @State private var dragTime: TimeInterval = 0
    @State private var showSleepSheet = false

    private var song: AudioFile? { audioManager.currentAudio }
    private var progress: TimeInterval { isDragging ? dragTime : audioManager.currentTime }
    private var duration: TimeInterval { max(audioManager.duration, 1) }

    var body: some View {
        ZStack {
            background
            VStack(spacing: 18) {
                topBar
                artwork
                titleBlock
                progressBlock
                controls
                engineBlock
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 24)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSleepSheet) { SleepTimerSheet() }
        .onAppear { dragTime = audioManager.currentTime }
    }

    private var background: some View {
        Group {
            if let artwork = song?.artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 28)
                    .opacity(0.38)
            } else {
                LinearGradient(colors: [Color(red: 0.12, green: 0.14, blue: 0.22), .black], startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea()
        .overlay(Color.black.opacity(0.42).ignoresSafeArea())
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.white.opacity(0.12)))
            }
            Spacer()
            Text("正在播放")
                .font(.subheadline.weight(.semibold))
            Spacer()
            Button { showSleepSheet = true } label: {
                Image(systemName: "moon.zzz")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.white.opacity(0.12)))
            }
        }
    }

    @ViewBuilder
    private var artwork: some View {
        let size: CGFloat = 280
        ZStack {
            ArtworkView(artwork: song?.artwork, artworkURL: song?.artworkURL, size: size, cornerRadius: 24)
                .shadow(color: .black.opacity(0.45), radius: 24, y: 12)

            if audioManager.engineKind == .playerB {
                Circle()
                    .trim(from: 0, to: duration > 0 ? progress / duration : 0)
                    .stroke(Color.orange, lineWidth: 5)
                    .frame(width: size + 18, height: size + 18)
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(.vertical, 4)
    }

    private var titleBlock: some View {
        VStack(spacing: 5) {
            Text(song?.displayTitle ?? "未在播放")
                .font(.title3.weight(.bold))
                .lineLimit(1)
            Text(song?.displayArtist ?? "未知艺术家")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if let album = song?.album, !album.isEmpty {
                Text(album)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
    }

    private var progressBlock: some View {
        VStack(spacing: 8) {
            Slider(
                value: Binding(
                    get: { progress },
                    set: { newValue in
                        dragTime = newValue
                        if !isDragging { audioManager.seek(to: newValue) }
                    }
                ),
                in: 0...duration,
                onEditingChanged: { editing in
                    isDragging = editing
                    if !editing {
                        audioManager.seek(to: dragTime)
                    }
                }
            )
            .tint(audioManager.engineKind == .playerB ? .orange : .accentColor)

            HStack {
                Text(formatTime(progress))
                Spacer()
                Text(formatTime(audioManager.duration))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
    }

    private var controls: some View {
        HStack(spacing: 28) {
            modeButton
            Button { audioManager.playPrevious() } label: {
                Image(systemName: "backward.fill")
                    .font(.title2)
            }
            Button { audioManager.togglePlayPause() } label: {
                Image(systemName: audioManager.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 68))
                    .foregroundStyle(audioManager.engineKind == .playerB ? .orange : .white)
            }
            Button { audioManager.playNext() } label: {
                Image(systemName: "forward.fill")
                    .font(.title2)
            }
            rateButton
        }
        .foregroundStyle(.white)
    }

    private var modeButton: some View {
        Button { audioManager.cyclePlayMode() } label: {
            Image(systemName: audioManager.isShuffleMode ? "shuffle" : (audioManager.repeatMode == .one ? "repeat.1" : "repeat"))
                .font(.title3)
                .foregroundStyle(audioManager.isShuffleMode || audioManager.repeatMode != .off ? .accentColor : .secondary)
        }
    }

    private var rateButton: some View {
        Menu {
            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { value in
                Button { audioManager.setRate(Float(value)) } label: {
                    Label("\(String(format: "%.2g", value))x", systemImage: audioManager.rate == Float(value) ? "checkmark" : "")
                }
            }
        } label: {
            Text("\(String(format: "%.2g", audioManager.rate))x")
                .font(.caption.weight(.bold))
                .frame(minWidth: 44, minHeight: 34)
                .background(Capsule().fill(.white.opacity(0.12)))
        }
    }

    private var engineBlock: some View {
        VStack(spacing: 8) {
            Picker("播放引擎", selection: Binding(
                get: { audioManager.engineKind },
                set: { audioManager.switchEngine(to: $0) }
            )) {
                ForEach(EngineKind.allCases) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)

            if audioManager.engineKind == .playerB {
                Text("播放器 B：AVAudioPlayer 独立控制逻辑；本地文件可用，在线试听请切回 A。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("播放器 A：AVPlayer，支持本地文件与 Audius 在线流式试听。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let error = audioManager.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

struct SleepTimerSheet: View {
    @EnvironmentObject private var audioManager: AudioManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section("到时停止") {
                    ForEach([15, 30, 60], id: \.self) { minutes in
                        Button {
                            audioManager.setSleep(minutes: minutes)
                            dismiss()
                        } label: {
                            HStack {
                                Text("\(minutes) 分钟")
                                Spacer()
                                if audioManager.sleepRemaining ?? 0 > 0 {
                                    Text(formatTime(audioManager.sleepRemaining ?? 0))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    Button("取消定时", role: .destructive) {
                        audioManager.setSleep(minutes: nil)
                        dismiss()
                    }
                }
            }
            .navigationTitle("睡眠定时")
        }
        .preferredColorScheme(.dark)
    }
}

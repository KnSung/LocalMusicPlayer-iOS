import SwiftUI

@MainActor
final class OnlineSearchViewModel: ObservableObject {
    @Published var query = ""
    @Published var tracks: [AudiusTrack] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func search() async {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            tracks = try await AudiusService.shared.search(keyword)
        } catch {
            tracks = []
            errorMessage = error.localizedDescription
        }
    }
}

struct OnlineSearchView: View {
    @EnvironmentObject private var audioManager: AudioManager
    @StateObject private var viewModel = OnlineSearchViewModel()

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 14) {
                    searchBar
                    notice
                    content
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 112)
            }
            .navigationTitle("Audius 在线试听")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索 Audius 歌曲或艺术家", text: $viewModel.query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button {
                Task { await viewModel.search() }
            } label: {
                if viewModel.isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text("搜索").font(.subheadline.weight(.bold))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(viewModel.isLoading)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.08)))
    }

    private var notice: some View {
        Text("仅使用 Audius 官方 API 搜索与流式试听；不提供下载，不接入其他版权抓取源。在线曲目使用播放器 A。")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var content: some View {
        if let error = viewModel.errorMessage {
            VStack(spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                Text("在线搜索暂时不可用")
                    .font(.headline)
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text("本地扫描和播放不受影响。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 40)
        } else if viewModel.tracks.isEmpty && !viewModel.isLoading {
            EmptyStateView(icon: "waveform", title: "输入关键词搜索在线曲目")
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(viewModel.tracks) { track in
                        OnlineTrackRow(track: track)
                            .environmentObject(audioManager)
                    }
                }
            }
        }
    }
}

struct OnlineTrackRow: View {
    let track: AudiusTrack
    @EnvironmentObject private var audioManager: AudioManager

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(artwork: nil, artworkURL: track.artworkURL, size: 48, cornerRadius: 10)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(track.displayArtist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()
            Text(formatTime(track.duration ?? 0))
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Button {
                guard let song = AudiusService.shared.makeAudioFile(from: track) else { return }
                audioManager.playOnline(song)
            } label: {
                Image(systemName: "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.accent)
            }
            .buttonStyle(.plain)

            Button {
                guard let song = AudiusService.shared.makeAudioFile(from: track) else { return }
                audioManager.enqueue(song)
            } label: {
                Image(systemName: "plus.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.05)))
    }
}

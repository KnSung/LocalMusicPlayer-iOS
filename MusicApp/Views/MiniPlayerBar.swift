import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject private var audioManager: AudioManager
    let onExpand: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(
                artwork: audioManager.currentAudio?.artwork,
                artworkURL: audioManager.currentAudio?.artworkURL,
                size: 44,
                cornerRadius: 9
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(audioManager.currentAudio?.displayTitle ?? "未在播放")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(audioManager.currentAudio?.displayArtist ?? "选择一首歌曲")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onExpand)

            Spacer(minLength: 4)

            Button {
                audioManager.togglePlayPause()
            } label: {
                Image(systemName: audioManager.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(.primary)
                    .frame(width: 38, height: 38)
            }
            .buttonStyle(.plain)

            Button {
                audioManager.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().frame(height: 0.5).foregroundStyle(.white.opacity(0.08)), alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 10)
        .shadow(color: .black.opacity(0.28), radius: 12, y: 4)
    }
}

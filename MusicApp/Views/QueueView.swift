import SwiftUI

struct QueueView: View {
    @EnvironmentObject private var audioManager: AudioManager

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                if audioManager.queue.isEmpty {
                    EmptyStateView(icon: "list.bullet", title: "播放队列为空")
                } else {
                    List {
                        ForEach(audioManager.queue) { song in
                            Button {
                                audioManager.play(songs: audioManager.queue, index: audioManager.queue.firstIndex(of: song) ?? 0)
                            } label: {
                                HStack(spacing: 12) {
                                    ArtworkView(artwork: song.artwork, artworkURL: song.artworkURL, size: 42, cornerRadius: 8)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(song.displayTitle)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        Text(song.displayArtist)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text(song.durationText)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(
                                audioManager.currentAudio?.id == song.id
                                    ? Color.accentColor.opacity(0.18)
                                    : Color.white.opacity(0.05)
                            )
                        }
                        .onMove(perform: audioManager.moveQueue)
                        .onDelete(perform: audioManager.removeFromQueue)
                    }
                    .listStyle(.plain)
                    .padding(.bottom, 100)
                }
            }
            .navigationTitle("播放队列")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack {
                        EditButton()
                        Button("清空", role: .destructive) { audioManager.clearQueue() }
                            .disabled(audioManager.queue.isEmpty)
                    }
                }
            }
        }
    }
}

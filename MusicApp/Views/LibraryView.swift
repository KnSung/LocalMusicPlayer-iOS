import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var audioManager: AudioManager
    @State private var showImportHelp = false

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        scanCard
                        if !audioManager.scanMessage.isEmpty {
                            Text(audioManager.scanMessage)
                                .font(.footnote)
                                .foregroundStyle(audioManager.skippedCount > 0 ? .orange : .secondary)
                                .padding(.horizontal, 4)
                        }
                        searchAndFilters
                        content
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 112)
                }
            }
            .navigationTitle("本地音乐")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showImportHelp) { ImportHelpSheet() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("扫描 Documents 中的音乐")
                .font(.title3.weight(.bold))
            Text("支持 MP3 / M4A / AAC / WAV / FLAC / AIFF；不支持的格式会跳过并汇总提示。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var scanCard: some View {
        VStack(spacing: 12) {
            Button {
                Task { await audioManager.refreshAudioFiles() }
            } label: {
                HStack {
                    if audioManager.isScanning {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text(audioManager.isScanning ? "正在扫描…" : "扫描音乐")
                        .fontWeight(.bold)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(audioManager.isScanning)

            Button {
                showImportHelp = true
            } label: {
                Label("如何把文件放入 App？", systemImage: "folder.badge.plus")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.06)))
    }

    private var searchAndFilters: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜索歌名、艺术家、专辑", text: $audioManager.searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))

            HStack {
                Picker("浏览方式", selection: $audioManager.browseMode) {
                    ForEach(LibraryBrowseMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Menu {
                    ForEach(LibrarySortOption.allCases) { option in
                        Button {
                            audioManager.sortOption = option
                        } label: {
                            Label(option.title, systemImage: audioManager.sortOption == option ? "checkmark" : "")
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .frame(width: 36, height: 36)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.08)))
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if audioManager.audioFiles.isEmpty && !audioManager.isScanning {
            emptyGuide
        } else if audioManager.filteredSongs.isEmpty {
            EmptyStateView(icon: "magnifyingglass", title: "没有匹配的歌曲")
        } else {
            ForEach(audioManager.groups) { group in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(group.title)
                            .font(.headline)
                        Spacer()
                        Text(group.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)

                    ForEach(group.songs) { song in
                        SongRow(song: song) {
                            audioManager.play(songs: group.songs, index: group.songs.firstIndex(of: song) ?? 0)
                        }
                    }
                }
                .padding(.bottom, 14)
            }
        }
    }

    private var emptyGuide: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "folder.music")
                .font(.system(size: 44))
                .foregroundStyle(.accent)
            Text("把音乐文件放到“我的 iPhone/本地音乐播放器/Music”，然后点扫描")
                .font(.body.weight(.semibold))
            Text("也可以在“文件”App 中选中音频，使用“打开方式”选择本 App。导入的文件会保存到 Music 目录。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                Text("当前扫描目录")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                Text(audioManager.musicPath)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.04)))
    }
}

struct SongRow: View {
    let song: AudioFile
    let onTap: () -> Void
    @EnvironmentObject private var audioManager: AudioManager

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ArtworkView(artwork: song.artwork, artworkURL: song.artworkURL, size: 48, cornerRadius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text(song.displayTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text("\(song.displayArtist) · \(song.displayAlbum)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if song.isOnline {
                    Text("在线")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                }
                Text(song.durationText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(audioManager.currentAudio?.id == song.id ? Color.accentColor.opacity(0.16) : Color.white.opacity(0.045))
            )
        }
        .buttonStyle(.plain)
    }
}

struct ImportHelpSheet: View {
    @EnvironmentObject private var audioManager: AudioManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section("方式一：文件 App 文件夹") {
                    Text("打开“文件”App → 浏览 → 我的 iPhone → 本地音乐播放器 → Music。")
                    Text("把 MP3、M4A、AAC、WAV、FLAC 或 AIFF 文件复制到这里，再回到 App 点“扫描音乐”。")
                }
                Section("方式二：打开方式导入") {
                    Text("在“文件”App 中长按音频文件，选择“共享/打开方式”，再选择“本地音乐播放器”。")
                    Text("导入后会自动保存到 Documents/Music，并重新扫描。")
                }
                Section("如果看不到文件夹") {
                    Text("确认 Xcode 工程的 Info.plist 已包含 UIFileSharingEnabled 与 LSSupportsOpeningDocumentsInPlace；重新安装到设备后，文件 App 才会显示该 App 的目录。")
                    Text("当前 Music 目录：\(audioManager.musicPath)")
                        .font(.caption2)
                        .textSelection(.enabled)
                }
            }
            .navigationTitle("导入音乐")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}

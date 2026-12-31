import Foundation
import UIKit

final class AudioFile: Identifiable, ObservableObject, Equatable, Hashable {
    let id: String
    let url: URL
    let filename: String
    let fileExtension: String

    @Published var title: String?
    @Published var artist: String?
    @Published var album: String?
    @Published var duration: TimeInterval?
    @Published var artwork: UIImage?
    var artworkURL: URL?

    var relativePath: String
    var fileSize: Int64?
    var isOnline: Bool
    var sourceName: String

    init(
        url: URL,
        title: String? = nil,
        artist: String? = nil,
        album: String? = nil,
        duration: TimeInterval? = nil,
        artwork: UIImage? = nil,
        artworkURL: URL? = nil,
        relativePath: String = "",
        fileSize: Int64? = nil,
        isOnline: Bool = false,
        sourceName: String = "本地文件"
    ) {
        self.id = url.absoluteString
        self.url = url
        self.filename = url.deletingPathExtension().lastPathComponent
        self.fileExtension = url.pathExtension
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.artwork = artwork
        self.artworkURL = artworkURL
        self.relativePath = relativePath
        self.fileSize = fileSize
        self.isOnline = isOnline
        self.sourceName = sourceName
    }

    static func == (lhs: AudioFile, rhs: AudioFile) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    var displayTitle: String {
        let value = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? filename : value
    }

    var displayArtist: String {
        let value = artist?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "未知艺术家" : value
    }

    var displayAlbum: String {
        let value = album?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "未知专辑" : value
    }

    var folderName: String {
        let folder = (relativePath as NSString).deletingLastPathComponent()
        return folder.isEmpty || folder == "." ? "Documents 根目录" : folder
    }

    var durationText: String {
        guard let duration, duration.isFinite, duration > 0 else { return "--:--" }
        let total = Int(duration.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    @MainActor
    static func create(from url: URL) async -> AudioFile {
        let metadata = await AudioMetadataManager.shared.extractMetadata(from: url)
        let artwork = await AudioMetadataManager.shared.extractArtwork(from: url)
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        let documents = MusicFileManager.shared.documentsDirectory
        let relative: String
        if url.path.hasPrefix(documents.path + "/") {
            relative = String(url.path.dropFirst(documents.path.count + 1))
        } else {
            relative = url.lastPathComponent
        }

        return AudioFile(
            url: url,
            title: metadata.title,
            artist: metadata.artist,
            album: metadata.album,
            duration: metadata.duration,
            artwork: artwork,
            relativePath: relative,
            fileSize: values?.fileSize.map(Int64.init),
            isOnline: false,
            sourceName: "本地文件"
        )
    }

    static func online(title: String, artist: String?, album: String?, streamURL: URL, artwork: UIImage? = nil) -> AudioFile {
        AudioFile(
            url: streamURL,
            title: title,
            artist: artist,
            album: album,
            artwork: artwork,
            relativePath: "",
            isOnline: true,
            sourceName: "Audius 在线试听"
        )
    }
}

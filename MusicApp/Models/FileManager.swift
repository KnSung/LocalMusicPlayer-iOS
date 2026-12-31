import Foundation

struct MusicScanResult {
    var urls: [URL]
    var skipped: [URL]
    var documentsDirectory: URL
    var musicDirectory: URL
}

final class MusicFileManager {
    static let shared = MusicFileManager()
    private let fileManager = FileManager.default

    static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "flac", "aiff", "aif"
    ]

    static let unsupportedAudioExtensions: Set<String> = [
        "ape", "dsd", "dff", "dsf", "opus", "ogg", "oga", "wma", "amr", "mka", "webm"
    ]

    private init() {}

    var documentsDirectory: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var musicDirectory: URL {
        let url = documentsDirectory.appendingPathComponent("Music", isDirectory: true)
        try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func ensureMusicDirectory() {
        _ = musicDirectory
    }

    func scanDetailed() -> MusicScanResult {
        let root = documentsDirectory
        let music = musicDirectory
        var seen = Set<String>()
        var urls: [URL] = []
        var skipped: [URL] = []

        for directory in [root, music] {
            guard let enumerator = fileManager.enumerator(
                at: directory,
                includingPropertiesForKeys: [.isDirectoryKey, .contentTypeKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for case let url as URL in enumerator {
                let path = url.standardizedFileURL.path
                guard !seen.contains(path) else { continue }
                seen.insert(path)

                let ext = url.pathExtension.lowercased()
                if Self.supportedExtensions.contains(ext) {
                    urls.append(url)
                } else if Self.unsupportedAudioExtensions.contains(ext) {
                    skipped.append(url)
                } else if let contentType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType,
                          contentType.conforms(to: .audio),
                          !Self.supportedExtensions.contains(ext) {
                    skipped.append(url)
                }
            }
        }

        urls.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        return MusicScanResult(urls: urls, skipped: skipped, documentsDirectory: root, musicDirectory: music)
    }

    func scanAudioFiles() -> [URL] {
        scanDetailed().urls
    }

    @discardableResult
    func importFile(from source: URL) -> URL? {
        let started = source.startAccessingSecurityScopedResource()
        defer { if started { source.stopAccessingSecurityScopedResource() } }

        let destination = uniqueURL(in: musicDirectory, named: source.lastPathComponent)
        do {
            let sourceURL = source.standardizedFileURL
            let destinationURL = destination.standardizedFileURL
            guard sourceURL != destinationURL else { return destinationURL }
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.copyItem(at: sourceURL, to: destinationURL)
            return destinationURL
        } catch {
            return nil
        }
    }

    private func uniqueURL(in directory: URL, named fileName: String) -> URL {
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        var candidate = directory.appendingPathComponent(fileName)
        var index = 1
        while fileManager.fileExists(atPath: candidate.path) {
            let name = ext.isEmpty ? "\(base)-\(index)" : "\(base)-\(index).\(ext)"
            candidate = directory.appendingPathComponent(name)
            index += 1
        }
        return candidate
    }
}

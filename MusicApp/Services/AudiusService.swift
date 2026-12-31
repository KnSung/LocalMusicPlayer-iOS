import Foundation

struct AudiusUser: Codable {
    let name: String?
}

struct AudiusArtwork: Codable {
    let urls: [String: String]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        var values: [String: String] = [:]
        for key in container.allKeys {
            if let value = try? container.decode(String.self, forKey: key) {
                values[key.stringValue] = value
            }
        }
        urls = values
    }

    var preferredURL: URL? {
        let candidates = ["1000x1000", "480x480", "150x150"]
        for key in candidates {
            if let value = urls[key], let url = URL(string: value) { return url }
        }
        return urls.values.compactMap(URL.init(string:)).first
    }
}

private struct DynamicCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }

    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}

struct AudiusTrack: Codable, Identifiable {
    let id: String
    let title: String?
    let duration: Double?
    let user: AudiusUser?
    let artwork: AudiusArtwork?

    var displayTitle: String { title?.isEmpty == false ? title! : "未知曲目" }
    var displayArtist: String { user?.name?.isEmpty == false ? user!.name! : "Audius 艺术家" }
    var artworkURL: URL? { artwork?.preferredURL }
}

struct AudiusSearchResponse: Codable {
    let data: [AudiusTrack]
}

enum AudiusError: LocalizedError {
    case invalidURL
    case http(Int)
    case empty
    case decode

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Audius 接口地址无效。"
        case .http(let code): return "Audius 请求失败（HTTP \(code)），请稍后重试。"
        case .empty: return "没有找到相关在线曲目。"
        case .decode: return "Audius 返回数据解析失败。"
        }
    }
}

actor AudiusService {
    static let shared = AudiusService()

    private let appName = "LocalMusicPlayer"
    private let hosts = [
        "https://discoveryprovider.audius.co",
        "https://discoveryprovider2.audius.co",
        "https://api.audius.co"
    ]

    func search(_ query: String) async throws -> [AudiusTrack] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { throw AudiusError.empty }

        var lastError: Error?
        for host in hosts {
            do {
                guard var components = URLComponents(string: "\(host)/v1/tracks/search") else {
                    throw AudiusError.invalidURL
                }
                components.queryItems = [
                    URLQueryItem(name: "query", value: keyword),
                    URLQueryItem(name: "app_name", value: appName)
                ]
                guard let url = components.url else { throw AudiusError.invalidURL }

                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw AudiusError.http((response as? HTTPURLResponse)?.statusCode ?? -1)
                }
                let decoded = try JSONDecoder().decode(AudiusSearchResponse.self, from: data)
                if decoded.data.isEmpty { throw AudiusError.empty }
                return decoded.data
            } catch {
                lastError = error
            }
        }
        throw lastError ?? AudiusError.http(-1)
    }

    nonisolated func streamURL(for trackID: String) -> URL? {
        guard let host = hosts.first else { return nil }
        return URL(string: "\(host)/v1/tracks/\(trackID)/stream?app_name=\(appName)")
    }

    nonisolated func makeAudioFile(from track: AudiusTrack) -> AudioFile? {
        guard let url = streamURL(for: track.id) else { return nil }
        let file = AudioFile(
            url: url,
            title: track.displayTitle,
            artist: track.displayArtist,
            album: "Audius",
            duration: track.duration,
            artworkURL: track.artworkURL,
            isOnline: true,
            sourceName: "Audius 流式试听"
        )
        return file
    }
}

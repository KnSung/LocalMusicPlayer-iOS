import Foundation

final class PlaybackStateManager {
    static let shared = PlaybackStateManager()
    private let defaults = UserDefaults.standard
    private let key = "local-music-player.playback-state.v2"

    private init() {}

    func savePlaybackState(_ state: PlaybackState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
    }

    func loadPlaybackState() -> PlaybackState? {
        guard let data = defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(PlaybackState.self, from: data) else {
            return nil
        }
        return state
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}

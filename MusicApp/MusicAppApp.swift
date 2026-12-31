import SwiftUI

@main
struct MusicAppApp: App {
    @StateObject private var audioManager = AudioManager.shared

    init() {
        MusicFileManager.shared.ensureMusicDirectory()
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(audioManager)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    Task { await audioManager.importIncomingURL(url) }
                }
        }
    }
}

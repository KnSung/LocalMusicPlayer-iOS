import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var audioManager: AudioManager
    @State private var selectedTab = 0
    @State private var showNowPlaying = false

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                LibraryView()
                    .tabItem { Label("曲库", systemImage: "music.note.list") }
                    .tag(0)

                QueueView()
                    .tabItem { Label("队列", systemImage: "list.bullet") }
                    .tag(1)

                OnlineSearchView()
                    .tabItem { Label("在线", systemImage: "waveform") }
                    .tag(2)

                SettingsView()
                    .tabItem { Label("设置", systemImage: "gearshape.fill") }
                    .tag(3)
            }
            .tint(.accentColor)

            if audioManager.currentAudio != nil {
                VStack {
                    Spacer()
                    MiniPlayerBar { showNowPlaying = true }
                        .padding(.bottom, 54)
                }
                .allowsHitTesting(true)
            }
        }
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView()
        }
    }
}

#Preview {
    MainTabView()
        .environmentObject(AudioManager.shared)
        .preferredColorScheme(.dark)
}

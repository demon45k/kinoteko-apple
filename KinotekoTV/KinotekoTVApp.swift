import SwiftUI
import AVFoundation

@main
struct KinotekoTVApp: App {
    @StateObject private var auth = AuthManager.shared

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            TVRootContainerView()
                .environmentObject(auth)
                .preferredColorScheme(.dark)
                .task {
                    await auth.verifyStoredToken()
                }
        }
    }
}

struct TVRootContainerView: View {
    @EnvironmentObject var auth: AuthManager

    var body: some View {
        ZStack {
            KinotekoConfig.backgroundColor.ignoresSafeArea()

            if auth.isChecking && !auth.isAuthenticated {
                VStack(spacing: 24) {
                    Text("KINOTEKO")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .tracking(8)
                        .foregroundColor(KinotekoConfig.accentColor)
                    ProgressView("Проверка VIP-доступа...")
                        .tint(KinotekoConfig.accentColor)
                }
            } else if auth.isAuthenticated {
                TVMainTabView()
            } else {
                TVAuthView()
            }
        }
    }
}

struct TVMainTabView: View {
    var body: some View {
        TabView {
            TVHomeView()
                .tabItem { Label("Главная", systemImage: "house.fill") }

            TVGridBrowseView(mode: .movies)
                .tabItem { Label("Фильмы", systemImage: "film.fill") }

            TVGridBrowseView(mode: .series)
                .tabItem { Label("Сериалы", systemImage: "tv.fill") }

            TVSearchView()
                .tabItem { Label("Поиск", systemImage: "magnifyingglass") }

            TVAccountView()
                .tabItem { Label("VIP Профиль", systemImage: "person.crop.circle.fill") }
        }
        .tint(KinotekoConfig.accentColor)
    }
}

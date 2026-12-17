import SwiftUI
import AVFoundation

@main
struct KinotekoIOSApp: App {
    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            KinotekoRootView()
                .preferredColorScheme(.dark)
        }
    }
}

struct KinotekoRootView: View {
    @State private var activePlayback: PlaybackRequest? = nil
    @State private var isLoading: Bool = true
    @State private var hasError: Bool = false
    @State private var reloadTrigger: UUID = UUID()

    var body: some View {
        ZStack {
            KinotekoConfig.backgroundColor.ignoresSafeArea()

            KinotekoPortalWebView(
                reloadTrigger: reloadTrigger,
                onLoadingChanged: { loading in
                    withAnimation(.easeOut(duration: 0.25)) {
                        isLoading = loading
                    }
                },
                onError: { err in
                    hasError = err
                },
                onNativePlay: { req in
                    activePlayback = req
                }
            )
            .ignoresSafeArea(.container, edges: .bottom)

            if isLoading && !hasError {
                ZStack {
                    KinotekoConfig.backgroundColor.ignoresSafeArea()
                    VStack(spacing: 16) {
                        Text("KINOTEKO")
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .tracking(4)
                            .foregroundColor(KinotekoConfig.accentColor)
                        ProgressView()
                            .tint(KinotekoConfig.accentColor)
                            .scaleEffect(1.2)
                    }
                }
                .transition(.opacity)
            }

            if hasError {
                VStack(spacing: 20) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 52))
                        .foregroundColor(KinotekoConfig.accentColor)
                    Text("KINOTEKO")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.white)
                    Text("Не удалось подключиться к серверу.\nПроверьте интернет-соединение.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.gray)
                        .padding(.horizontal, 32)
                    Button {
                        hasError = false
                        isLoading = true
                        reloadTrigger = UUID()
                    } label: {
                        Text("Повторить")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal, 32)
                            .padding(.vertical, 14)
                            .background(KinotekoConfig.accentColor)
                            .cornerRadius(14)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(KinotekoConfig.backgroundColor.ignoresSafeArea())
            }
        }
        .fullScreenCover(item: $activePlayback) { req in
            NativeVideoPlayerView(request: req)
                .ignoresSafeArea()
        }
        .statusBarHidden(false)
    }
}

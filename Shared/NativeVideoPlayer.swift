import SwiftUI
import AVKit
import AVFoundation

struct PlaybackRequest: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let url: URL
    let resumeKey: String?
}

struct NativeVideoPlayerView: UIViewControllerRepresentable {
    let request: PlaybackRequest
    var onDismiss: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(resumeKey: request.resumeKey, onDismiss: onDismiss)
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)

        var headers: [String: String] = [
            "User-Agent": "KinotekoApple/1.0 (Apple; AVPlayer)"
        ]
        if let cookies = HTTPCookieStorage.shared.cookies(for: KinotekoConfig.baseURL), !cookies.isEmpty {
            let cookieHeader = HTTPCookie.requestHeaderFields(with: cookies)
            for (k, v) in cookieHeader { headers[k] = v }
        }

        let asset = AVURLAsset(url: request.url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let item = AVPlayerItem(asset: asset)

        let titleMeta = AVMutableMetadataItem()
        titleMeta.identifier = .commonIdentifierTitle
        titleMeta.value = request.title as NSString
        item.externalMetadata = [titleMeta]

        let player = AVPlayer(playerItem: item)
        player.allowsExternalPlayback = true

        if let key = request.resumeKey {
            let saved = UserDefaults.standard.double(forKey: "kt_pos_\(key)")
            if saved > 15 {
                player.seek(to: CMTime(seconds: saved, preferredTimescale: 1))
            }
        }

        let vc = AVPlayerViewController()
        vc.player = player
        vc.delegate = context.coordinator
        #if os(iOS)
        vc.allowsPictureInPicturePlayback = true
        vc.canStartPictureInPictureAutomaticallyFromInline = true
        vc.entersFullScreenWhenPlaybackBegins = true
        vc.exitsFullScreenWhenPlaybackEnds = false
        #endif

        context.coordinator.attach(player: player)
        player.play()
        return vc
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: Coordinator) {
        coordinator.saveAndCleanup()
        uiViewController.player?.pause()
        uiViewController.player = nil
    }

    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        private let resumeKey: String?
        private let onDismiss: (() -> Void)?
        private weak var player: AVPlayer?
        private var timeObserver: Any?

        init(resumeKey: String?, onDismiss: (() -> Void)?) {
            self.resumeKey = resumeKey
            self.onDismiss = onDismiss
        }

        func attach(player: AVPlayer) {
            self.player = player
            guard let key = resumeKey else { return }
            timeObserver = player.addPeriodicTimeObserver(
                forInterval: CMTime(seconds: 5, preferredTimescale: 1),
                queue: .main
            ) { [weak player] time in
                guard let player = player, let dur = player.currentItem?.duration.seconds, dur.isFinite, dur > 60 else { return }
                let sec = time.seconds
                if sec.isFinite && sec > 10 && sec < (dur - 60) {
                    UserDefaults.standard.set(sec, forKey: "kt_pos_\(key)")
                } else if sec >= (dur - 60) {
                    UserDefaults.standard.removeObject(forKey: "kt_pos_\(key)")
                }
            }
        }

        func saveAndCleanup() {
            if let obs = timeObserver, let p = player {
                p.removeTimeObserver(obs)
                timeObserver = nil
            }
            if let key = resumeKey, let p = player {
                let sec = p.currentTime().seconds
                if sec.isFinite && sec > 10 {
                    UserDefaults.standard.set(sec, forKey: "kt_pos_\(key)")
                }
            }
        }
    }
}

import Foundation
import SwiftUI

enum KinotekoConfig {
    static let baseURL = URL(string: "https://kinoteko.online")!
    static let portalURL = URL(string: "https://kinoteko.online/")!
    static let authBaseURL = "https://kinoteko.online/api/v1/auth"
    static let tmdbAPIBase = "https://kinoteko.online/tmdb/api/3"
    static let tmdbImageBase = "https://kinoteko.online/tmdb/img/t/p"
    static let tmdbAPIKey = "4ef0d7355d9ffb5151e987764708ce96"
    static let gstRemuxBase = "https://kinoteko.online/gst/start.m3u8"
    static let telegramBotURL = "https://t.me/Kinoteko_Bot"

    static let backgroundColor = Color(red: 9/255, green: 9/255, blue: 12/255)
    static let surfaceColor = Color(red: 20/255, green: 21/255, blue: 28/255)
    static let accentColor = Color(red: 255/255, green: 107/255, blue: 0/255)
    static let accentLightColor = Color(red: 255/255, green: 154/255, blue: 60/255)

    static func posterURL(_ path: String?, size: String = "w500") -> URL? {
        guard let path = path, !path.isEmpty else { return nil }
        if path.hasPrefix("http://") || path.hasPrefix("https://") {
            return URL(string: path)
        }
        let clean = path.hasPrefix("/") ? path : "/\(path)"
        return URL(string: "\(tmdbImageBase)/\(size)\(clean)")
    }

    static func backdropURL(_ path: String?, size: String = "w1280") -> URL? {
        posterURL(path, size: size)
    }

    /// Normalize Lampac / TorrServer stream URLs to HTTPS on kinoteko.online
    /// and wrap raw MKV/TorrServer URLs through Kinoteko's server-side fMP4 HLS remuxer
    /// so Apple's native AVPlayer plays them smoothly on iOS & tvOS.
    static func playableURL(from rawURL: String, audioIndex: Int = 0, token: String? = nil) -> URL? {
        var urlStr = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !urlStr.isEmpty else { return nil }

        if urlStr.hasPrefix("/") {
            urlStr = "https://kinoteko.online\(urlStr)"
        }
        urlStr = urlStr
            .replacingOccurrences(of: "http://127.0.0.1:9118/", with: "https://kinoteko.online/")
            .replacingOccurrences(of: "http://kinoteko.online/", with: "https://kinoteko.online/")
            .replacingOccurrences(of: "http://172.27.30.181:8090/", with: "https://kinoteko.online/ts/")

        let lower = urlStr.lowercased()
        let needsRemux = (lower.contains("/ts/stream") || lower.contains(":8090/stream") || lower.hasSuffix(".mkv"))
            && !lower.contains("/gst/start.m3u8")

        if needsRemux {
            let directForRemux = urlStr.replacingOccurrences(of: "https://kinoteko.online/ts/", with: "http://172.27.30.181:8090/")
            if let data = directForRemux.data(using: .utf8) {
                let b64 = data.base64EncodedString()
                var allowed = CharacterSet.urlQueryAllowed
                allowed.remove(charactersIn: "+/=")
                let encoded = b64.addingPercentEncoding(withAllowedCharacters: allowed) ?? b64
                var remux = "\(gstRemuxBase)?linkencode=\(encoded)&audio=\(audioIndex)"
                if let tok = token, !tok.isEmpty,
                   let tokEnc = tok.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                    remux += "&token=\(tokEnc)"
                }
                return URL(string: remux)
            }
        }

        return URL(string: urlStr)
    }
}

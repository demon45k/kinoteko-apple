import Foundation

// MARK: - TMDB Models

struct TMDBPageResponse: Codable {
    let page: Int?
    let results: [TMDBItem]
}

struct TMDBItem: Codable, Identifiable, Hashable {
    let id: Int
    let title: String?
    let name: String?
    let originalTitle: String?
    let originalName: String?
    let overview: String?
    let posterPath: String?
    let backdropPath: String?
    let releaseDate: String?
    let firstAirDate: String?
    let voteAverage: Double?
    let mediaType: String?

    enum CodingKeys: String, CodingKey {
        case id, title, name, overview
        case originalTitle = "original_title"
        case originalName = "original_name"
        case posterPath = "poster_path"
        case backdropPath = "backdrop_path"
        case releaseDate = "release_date"
        case firstAirDate = "first_air_date"
        case voteAverage = "vote_average"
        case mediaType = "media_type"
    }

    var displayTitle: String {
        (title?.isEmpty == false ? title : nil)
            ?? (name?.isEmpty == false ? name : nil)
            ?? originalTitle
            ?? originalName
            ?? "Без названия"
    }

    var origTitle: String {
        originalTitle ?? originalName ?? displayTitle
    }

    var isSeries: Bool {
        if let mt = mediaType { return mt == "tv" }
        return name != nil && title == nil
    }

    var year: String {
        let raw = releaseDate ?? firstAirDate ?? ""
        return String(raw.prefix(4))
    }

    var ratingText: String {
        guard let v = voteAverage, v > 0 else { return "" }
        return String(format: "%.1f", v)
    }
}

struct TMDBExternalIDs: Codable {
    let imdbId: String?
    enum CodingKeys: String, CodingKey {
        case imdbId = "imdb_id"
    }
}

// MARK: - Lampac Models

struct LampacBalancer: Codable, Identifiable, Hashable {
    var id: String { balanser ?? name }
    let name: String
    let url: String
    let balanser: String?
    let show: Bool?
}

struct StreamVariant: Identifiable, Hashable {
    let id = UUID()
    let label: String
    let url: String
}

struct PlayableMedia: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let subtitle: String
    let primaryURL: String
    let method: String // "play" or "call"
    let qualities: [StreamVariant]
    let maxQuality: String
}

struct LampacSeason: Identifiable, Hashable {
    let id: String
    let name: String
    let url: String
}

struct LampacVoice: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let url: String
    let active: Bool
}

struct LampacSimilar: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let year: String
    let url: String
    let img: String?
}

enum LampacResponse {
    case movies([PlayableMedia])
    case seasons([LampacSeason])
    case episodes(voices: [LampacVoice], items: [PlayableMedia])
    case similar([LampacSimilar])
    case empty
}

// MARK: - API Client

final class KinotekoAPI {
    static let shared = KinotekoAPI()

    private var session: URLSession {
        let cfg = URLSessionConfiguration.default
        cfg.httpCookieStorage = HTTPCookieStorage.shared
        cfg.httpCookieAcceptPolicy = .always
        cfg.httpShouldSetCookies = true
        cfg.timeoutIntervalForRequest = 25
        cfg.timeoutIntervalForResource = 60
        return URLSession(configuration: cfg)
    }

    // MARK: TMDB Catalog via Kinoteko Proxy

    func fetchTMDBList(path: String, query: [String: String] = [:]) async throws -> [TMDBItem] {
        var comps = URLComponents(string: "\(KinotekoConfig.tmdbAPIBase)\(path)")!
        var items = [
            URLQueryItem(name: "api_key", value: KinotekoConfig.tmdbAPIKey),
            URLQueryItem(name: "language", value: "ru-RU")
        ]
        for (k, v) in query {
            items.append(URLQueryItem(name: k, value: v))
        }
        comps.queryItems = items
        guard let url = comps.url else { return [] }
        let (data, _) = try await session.data(from: url)
        let page = try JSONDecoder().decode(TMDBPageResponse.self, from: data)
        return page.results.filter { $0.mediaType != "person" }
    }

    func fetchTrending() async throws -> [TMDBItem] {
        try await fetchTMDBList(path: "/trending/all/week", query: ["page": "1"])
    }

    func fetchPopularMovies(page: Int = 1) async throws -> [TMDBItem] {
        try await fetchTMDBList(path: "/movie/popular", query: ["page": "\(page)"])
    }

    func fetchTopMovies(page: Int = 1) async throws -> [TMDBItem] {
        try await fetchTMDBList(path: "/movie/top_rated", query: ["page": "\(page)"])
    }

    func fetchNowPlayingMovies(page: Int = 1) async throws -> [TMDBItem] {
        try await fetchTMDBList(path: "/movie/now_playing", query: ["page": "\(page)"])
    }

    func fetchPopularSeries(page: Int = 1) async throws -> [TMDBItem] {
        try await fetchTMDBList(path: "/tv/popular", query: ["page": "\(page)"])
    }

    func fetchTopSeries(page: Int = 1) async throws -> [TMDBItem] {
        try await fetchTMDBList(path: "/tv/top_rated", query: ["page": "\(page)"])
    }

    func search(query: String) async throws -> [TMDBItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return try await fetchTMDBList(path: "/search/multi", query: ["query": trimmed, "page": "1"])
    }

    func fetchImdbId(for item: TMDBItem) async -> String {
        let kind = item.isSeries ? "tv" : "movie"
        guard let url = URL(string: "\(KinotekoConfig.tmdbAPIBase)/\(kind)/\(item.id)/external_ids?api_key=\(KinotekoConfig.tmdbAPIKey)") else {
            return ""
        }
        do {
            let (data, _) = try await session.data(from: url)
            let ext = try JSONDecoder().decode(TMDBExternalIDs.self, from: data)
            return ext.imdbId ?? ""
        } catch {
            return ""
        }
    }

    // MARK: Lampac Streaming Balancers

    func fetchBalancers(for item: TMDBItem, imdbId: String, token: String) async throws -> [LampacBalancer] {
        var comps = URLComponents(string: "https://kinoteko.online/lite/events")!
        comps.queryItems = [
            URLQueryItem(name: "id", value: "\(item.id)"),
            URLQueryItem(name: "imdb_id", value: imdbId),
            URLQueryItem(name: "title", value: item.displayTitle),
            URLQueryItem(name: "original_title", value: item.origTitle),
            URLQueryItem(name: "year", value: item.year),
            URLQueryItem(name: "serial", value: item.isSeries ? "1" : "0"),
            URLQueryItem(name: "token", value: token)
        ]
        guard let url = comps.url else { return [] }
        let (data, _) = try await session.data(from: url)
        let list = try JSONDecoder().decode([LampacBalancer].self, from: data)
        return list.filter { $0.show != false }
    }

    func fetchBalancerContent(balancerURL: String, item: TMDBItem? = nil, imdbId: String = "", token: String) async throws -> LampacResponse {
        var normalized = balancerURL
            .replacingOccurrences(of: "http://127.0.0.1:9118/", with: "https://kinoteko.online/")
            .replacingOccurrences(of: "http://kinoteko.online/", with: "https://kinoteko.online/")
        if normalized.hasPrefix("/") {
            normalized = "https://kinoteko.online\(normalized)"
        }

        guard var comps = URLComponents(string: normalized) else { return .empty }
        var q = comps.queryItems ?? []
        func setIfMissing(_ name: String, _ val: String) {
            if !q.contains(where: { $0.name.lowercased() == name.lowercased() }) && !val.isEmpty {
                q.append(URLQueryItem(name: name, value: val))
            }
        }
        setIfMissing("rjson", "true")
        if !token.isEmpty { setIfMissing("token", token) }
        if let item = item {
            setIfMissing("id", "\(item.id)")
            setIfMissing("imdb_id", imdbId)
            setIfMissing("title", item.displayTitle)
            setIfMissing("original_title", item.origTitle)
            setIfMissing("year", item.year)
            setIfMissing("serial", item.isSeries ? "1" : "0")
        }
        comps.queryItems = q

        guard let finalURL = comps.url else { return .empty }
        let (data, _) = try await session.data(from: finalURL)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return .empty
        }

        let type = (json["type"] as? String ?? "").lowercased()
        let rawData = json["data"] as? [[String: Any]] ?? []

        switch type {
        case "movie":
            return .movies(parsePlayables(rawData))

        case "season":
            let seasons: [LampacSeason] = rawData.compactMap { row in
                guard let url = row["url"] as? String else { return nil }
                let name = (row["name"] as? String) ?? (row["title"] as? String) ?? "Сезон"
                let idStr = "\(row["id"] ?? name)"
                return LampacSeason(id: idStr, name: name, url: url)
            }
            return .seasons(seasons)

        case "episode":
            let rawVoices = json["voice"] as? [[String: Any]] ?? []
            let voices: [LampacVoice] = rawVoices.compactMap { v in
                guard let url = v["url"] as? String else { return nil }
                let name = (v["name"] as? String) ?? "Озвучка"
                let active = (v["active"] as? Bool) ?? false
                return LampacVoice(name: name, url: url, active: active)
            }
            return .episodes(voices: voices, items: parsePlayables(rawData))

        case "similar":
            let sims: [LampacSimilar] = rawData.compactMap { row in
                guard let url = row["url"] as? String else { return nil }
                let title = (row["title"] as? String) ?? (row["name"] as? String) ?? "Вариант"
                let year = "\(row["year"] ?? "")"
                let img = row["img"] as? String
                return LampacSimilar(title: title, year: year, url: url, img: img)
            }
            return .similar(sims)

        default:
            let playables = parsePlayables(rawData)
            return playables.isEmpty ? .empty : .movies(playables)
        }
    }

    /// Resolve `method == "call"` endpoints into a direct stream URL + quality dictionary.
    func resolveCallStream(url rawURL: String, token: String) async throws -> (String, [StreamVariant]) {
        var normalized = rawURL
            .replacingOccurrences(of: "http://127.0.0.1:9118/", with: "https://kinoteko.online/")
            .replacingOccurrences(of: "http://kinoteko.online/", with: "https://kinoteko.online/")
        if normalized.hasPrefix("/") { normalized = "https://kinoteko.online\(normalized)" }

        guard var comps = URLComponents(string: normalized) else { return (normalized, []) }
        var q = comps.queryItems ?? []
        if !token.isEmpty && !q.contains(where: { $0.name == "token" }) {
            q.append(URLQueryItem(name: "token", value: token))
        }
        comps.queryItems = q
        guard let url = comps.url else { return (normalized, []) }

        let (data, _) = try await session.data(from: url)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (normalized, [])
        }
        let mainURL = (json["url"] as? String) ?? normalized
        let quals = parseQualities(json["quality"] as? [String: Any])
        return (mainURL, quals)
    }

    private func parsePlayables(_ rows: [[String: Any]]) -> [PlayableMedia] {
        rows.compactMap { row in
            guard let url = row["url"] as? String, !url.isEmpty else { return nil }
            let method = (row["method"] as? String) ?? "play"
            let name = (row["translate"] as? String)
                ?? (row["name"] as? String)
                ?? (row["title"] as? String)
                ?? "Смотреть"
            let details = (row["details"] as? String)
                ?? (row["maxquality"] as? String)
                ?? ""
            let maxQ = (row["maxquality"] as? String) ?? ""
            let quals = parseQualities(row["quality"] as? [String: Any])
            return PlayableMedia(
                title: name,
                subtitle: details,
                primaryURL: url,
                method: method,
                qualities: quals,
                maxQuality: maxQ
            )
        }
    }

    private func parseQualities(_ dict: [String: Any]?) -> [StreamVariant] {
        guard let dict = dict else { return [] }
        let order = ["2160p", "4K", "1440p", "1080p Ultra", "1080p", "720p", "480p", "360p"]
        let pairs: [StreamVariant] = dict.compactMap { k, v in
            guard let s = v as? String, !s.isEmpty else { return nil }
            return StreamVariant(label: k, url: s)
        }
        return pairs.sorted { a, b in
            let ia = order.firstIndex(of: a.label) ?? 99
            let ib = order.firstIndex(of: b.label) ?? 99
            if ia != ib { return ia < ib }
            return a.label > b.label
        }
    }
}

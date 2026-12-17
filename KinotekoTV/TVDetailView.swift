import SwiftUI

struct TVDetailView: View {
    @EnvironmentObject var auth: AuthManager
    let item: TMDBItem

    @State private var imdbId: String = ""
    @State private var balancers: [LampacBalancer] = []
    @State private var selectedBalancer: LampacBalancer?
    @State private var response: LampacResponse = .empty
    @State private var isLoadingSources = true
    @State private var statusMessage: String = "Поиск источников Kinoteko..."
    @State private var activePlayback: PlaybackRequest?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                headerSection
                balancerBar
                sourcesSection
            }
            .padding(.bottom, 100)
        }
        .background(KinotekoConfig.backgroundColor.ignoresSafeArea())
        .fullScreenCover(item: $activePlayback) { req in
            NativeVideoPlayerView(request: req)
                .ignoresSafeArea()
        }
        .task {
            await loadBalancers()
        }
    }

    private var headerSection: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: KinotekoConfig.backdropURL(item.backdropPath, size: "w1280")) { img in
                img.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                KinotekoConfig.surfaceColor
            }
            .frame(height: 460)
            .clipped()
            .opacity(0.45)

            LinearGradient(
                colors: [.clear, KinotekoConfig.backgroundColor],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: 48) {
                AsyncImage(url: KinotekoConfig.posterURL(item.posterPath, size: "w342")) { img in
                    img.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    KinotekoConfig.surfaceColor
                }
                .frame(width: 240, height: 360)
                .clipped()
                .cornerRadius(20)
                .shadow(radius: 20)

                VStack(alignment: .leading, spacing: 16) {
                    Text(item.displayTitle)
                        .font(.system(size: 48, weight: .black))
                        .foregroundColor(.white)
                    HStack(spacing: 20) {
                        if !item.year.isEmpty { Text(item.year).foregroundColor(.gray) }
                        if !item.ratingText.isEmpty {
                            Label(item.ratingText, systemImage: "star.fill").foregroundColor(.yellow)
                        }
                        Text(item.isSeries ? "Сериал" : "Фильм")
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(KinotekoConfig.surfaceColor)
                            .cornerRadius(8)
                    }
                    if let ov = item.overview, !ov.isEmpty {
                        Text(ov)
                            .font(.callout)
                            .foregroundColor(.white.opacity(0.85))
                            .lineLimit(4)
                            .frame(maxWidth: 960, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 80)
            .padding(.bottom, 20)
        }
        .frame(height: 460)
    }

    private var balancerBar: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Источники")
                .font(.headline)
                .foregroundColor(.gray)
                .padding(.horizontal, 80)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(balancers) { b in
                        Button {
                            selectedBalancer = b
                            Task { await loadContent(url: b.url, attachItem: true) }
                        } label: {
                            Text(b.name)
                                .font(.callout.bold())
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                                .background(selectedBalancer?.id == b.id ? KinotekoConfig.accentColor : KinotekoConfig.surfaceColor)
                                .cornerRadius(12)
                        }
                    }
                }
                .padding(.horizontal, 80)
            }
        }
    }

    @ViewBuilder
    private var sourcesSection: some View {
        VStack(alignment: .leading, spacing: 24) {
            if isLoadingSources {
                HStack(spacing: 16) {
                    ProgressView().tint(KinotekoConfig.accentColor)
                    Text(statusMessage).foregroundColor(.gray)
                }
                .padding(.horizontal, 80)
            } else {
                switch response {
                case .movies(let list):
                    playableListView(list, heading: "Доступные потоки")

                case .seasons(let seasons):
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Выберите сезон")
                            .font(.title3.bold())
                            .padding(.horizontal, 80)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 20) {
                                ForEach(seasons) { s in
                                    Button(s.name) {
                                        Task { await loadContent(url: s.url, attachItem: false) }
                                    }
                                }
                            }
                            .padding(.horizontal, 80)
                        }
                    }

                case .episodes(let voices, let episodes):
                    VStack(alignment: .leading, spacing: 24) {
                        if !voices.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Озвучка")
                                    .font(.headline)
                                    .foregroundColor(.gray)
                                    .padding(.horizontal, 80)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 18) {
                                        ForEach(voices) { v in
                                            Button {
                                                Task { await loadContent(url: v.url, attachItem: false) }
                                            } label: {
                                                Text(v.name)
                                                    .padding(.horizontal, 18)
                                                    .padding(.vertical, 10)
                                                    .background(v.active ? KinotekoConfig.accentColor : KinotekoConfig.surfaceColor)
                                                    .cornerRadius(10)
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 80)
                                }
                            }
                        }
                        playableListView(episodes, heading: "Серии")
                    }

                case .similar(let sims):
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Выберите совпадение")
                            .font(.title3.bold())
                            .padding(.horizontal, 80)
                        ForEach(sims) { sim in
                            Button {
                                Task { await loadContent(url: sim.url, attachItem: false) }
                            } label: {
                                HStack {
                                    Text(sim.title).font(.headline)
                                    Spacer()
                                    if !sim.year.isEmpty { Text(sim.year).foregroundColor(.gray) }
                                }
                                .padding(20)
                                .background(KinotekoConfig.surfaceColor)
                                .cornerRadius(14)
                            }
                            .padding(.horizontal, 80)
                        }
                    }

                case .empty:
                    Text("На этом источнике потоков не найдено. Выберите другой источник выше.")
                        .foregroundColor(.gray)
                        .padding(.horizontal, 80)
                }
            }
        }
    }

    private func playableListView(_ list: [PlayableMedia], heading: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(heading)
                .font(.title3.bold())
                .padding(.horizontal, 80)

            ForEach(list) { media in
                VStack(alignment: .leading, spacing: 12) {
                    Button {
                        Task { await startPlayback(media: media, specificURL: nil) }
                    } label: {
                        HStack(spacing: 20) {
                            Image(systemName: "play.circle.fill")
                                .font(.title)
                                .foregroundColor(KinotekoConfig.accentColor)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(media.title)
                                    .font(.headline)
                                    .foregroundColor(.white)
                                if !media.subtitle.isEmpty {
                                    Text(media.subtitle)
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                            }
                            Spacer()
                            if !media.maxQuality.isEmpty {
                                Text(media.maxQuality)
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(KinotekoConfig.accentColor.opacity(0.25))
                                    .foregroundColor(KinotekoConfig.accentLightColor)
                                    .cornerRadius(8)
                            }
                        }
                        .padding(20)
                        .background(KinotekoConfig.surfaceColor)
                        .cornerRadius(16)
                    }

                    if media.qualities.count > 1 {
                        HStack(spacing: 14) {
                            ForEach(media.qualities) { q in
                                Button(q.label) {
                                    Task { await startPlayback(media: media, specificURL: q.url) }
                                }
                                .font(.caption.bold())
                            }
                        }
                        .padding(.leading, 16)
                    }
                }
                .padding(.horizontal, 80)
            }
        }
    }

    private func loadBalancers() async {
        isLoadingSources = true
        statusMessage = "Поиск источников Kinoteko..."
        imdbId = await KinotekoAPI.shared.fetchImdbId(for: item)
        do {
            let list = try await KinotekoAPI.shared.fetchBalancers(for: item, imdbId: imdbId, token: auth.token)
            balancers = list
            if let first = list.first {
                selectedBalancer = first
                await loadContent(url: first.url, attachItem: true)
            } else {
                isLoadingSources = false
                response = .empty
            }
        } catch {
            isLoadingSources = false
            response = .empty
        }
    }

    private func loadContent(url: String, attachItem: Bool) async {
        isLoadingSources = true
        statusMessage = "Загрузка потоков..."
        defer { isLoadingSources = false }
        do {
            let res = try await KinotekoAPI.shared.fetchBalancerContent(
                balancerURL: url,
                item: attachItem ? item : nil,
                imdbId: imdbId,
                token: auth.token
            )
            // If similar list has an exact year match and 1-2 items, user can pick or auto-follow
            response = res
        } catch {
            response = .empty
        }
    }

    private func startPlayback(media: PlayableMedia, specificURL: String?) async {
        var rawURL = specificURL ?? media.primaryURL
        if specificURL == nil && media.method.lowercased() == "call" {
            if let (resolved, quals) = try? await KinotekoAPI.shared.resolveCallStream(url: rawURL, token: auth.token) {
                rawURL = quals.first?.url ?? resolved
            }
        } else if specificURL == nil, let best = media.qualities.first?.url {
            rawURL = best
        }

        guard let finalURL = KinotekoConfig.playableURL(from: rawURL, token: auth.token) else { return }
        let key = "\(item.id)_\(media.title)"
        activePlayback = PlaybackRequest(
            title: "\(item.displayTitle) — \(media.title)",
            url: finalURL,
            resumeKey: key
        )
    }
}

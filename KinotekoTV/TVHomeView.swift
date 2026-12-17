import SwiftUI

struct TVHomeView: View {
    @State private var trending: [TMDBItem] = []
    @State private var popularMovies: [TMDBItem] = []
    @State private var nowPlaying: [TMDBItem] = []
    @State private var popularSeries: [TMDBItem] = []
    @State private var topMovies: [TMDBItem] = []
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 50) {
                    if let hero = trending.first {
                        TVHeroBanner(item: hero)
                    }

                    if isLoading && trending.isEmpty {
                        HStack {
                            Spacer()
                            ProgressView("Загрузка каталога Kinoteko...")
                                .tint(KinotekoConfig.accentColor)
                            Spacer()
                        }
                        .padding(.vertical, 120)
                    } else {
                        if !trending.isEmpty {
                            TVPosterShelf(title: "В тренде сейчас", items: trending)
                        }
                        if !nowPlaying.isEmpty {
                            TVPosterShelf(title: "Новинки кино", items: nowPlaying)
                        }
                        if !popularMovies.isEmpty {
                            TVPosterShelf(title: "Популярные фильмы", items: popularMovies)
                        }
                        if !popularSeries.isEmpty {
                            TVPosterShelf(title: "Популярные сериалы", items: popularSeries)
                        }
                        if !topMovies.isEmpty {
                            TVPosterShelf(title: "Топ рейтинга", items: topMovies)
                        }
                    }
                }
                .padding(.bottom, 80)
            }
            .background(KinotekoConfig.backgroundColor.ignoresSafeArea())
            .navigationDestination(for: TMDBItem.self) { item in
                TVDetailView(item: item)
            }
            .task {
                guard trending.isEmpty else { return }
                await loadCatalog()
            }
        }
    }

    private func loadCatalog() async {
        isLoading = true
        defer { isLoading = false }
        async let t = try? KinotekoAPI.shared.fetchTrending()
        async let n = try? KinotekoAPI.shared.fetchNowPlayingMovies()
        async let pm = try? KinotekoAPI.shared.fetchPopularMovies()
        async let ps = try? KinotekoAPI.shared.fetchPopularSeries()
        async let tm = try? KinotekoAPI.shared.fetchTopMovies()
        let (tr, np, pmo, pse, tmo) = await (t, n, pm, ps, tm)
        trending = tr ?? []
        nowPlaying = np ?? []
        popularMovies = pmo ?? []
        popularSeries = pse ?? []
        topMovies = tmo ?? []
    }
}

struct TVHeroBanner: View {
    let item: TMDBItem

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: KinotekoConfig.backdropURL(item.backdropPath, size: "w1280")) { img in
                img.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                KinotekoConfig.surfaceColor
            }
            .frame(height: 540)
            .clipped()

            LinearGradient(
                colors: [.clear, KinotekoConfig.backgroundColor.opacity(0.65), KinotekoConfig.backgroundColor],
                startPoint: .top,
                endPoint: .bottom
            )

            LinearGradient(
                colors: [KinotekoConfig.backgroundColor.opacity(0.9), .clear],
                startPoint: .leading,
                endPoint: .center
            )

            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    Text("KINOTEKO 4K")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(KinotekoConfig.accentColor)
                        .cornerRadius(8)
                    if !item.year.isEmpty {
                        Text(item.year).foregroundColor(.white.opacity(0.85))
                    }
                    if !item.ratingText.isEmpty {
                        Label(item.ratingText, systemImage: "star.fill")
                            .foregroundColor(.yellow)
                    }
                }
                Text(item.displayTitle)
                    .font(.system(size: 54, weight: .black))
                    .foregroundColor(.white)
                    .lineLimit(2)
                if let ov = item.overview, !ov.isEmpty {
                    Text(ov)
                        .font(.callout)
                        .foregroundColor(.white.opacity(0.8))
                        .lineLimit(3)
                        .frame(maxWidth: 820, alignment: .leading)
                }
                NavigationLink(value: item) {
                    Label("Смотреть", systemImage: "play.fill")
                        .font(.headline.bold())
                        .padding(.horizontal, 28)
                        .padding(.vertical, 10)
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 80)
            .padding(.bottom, 50)
        }
        .frame(height: 540)
    }
}

struct TVPosterShelf: View {
    let title: String
    let items: [TMDBItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(title)
                .font(.title2.bold())
                .foregroundColor(.white)
                .padding(.horizontal, 80)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 36) {
                    ForEach(items) { item in
                        TVPosterCard(item: item)
                    }
                }
                .padding(.horizontal, 80)
                .padding(.vertical, 24)
            }
        }
    }
}

struct TVPosterCard: View {
    let item: TMDBItem

    var body: some View {
        NavigationLink(value: item) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    AsyncImage(url: KinotekoConfig.posterURL(item.posterPath, size: "w342")) { img in
                        img.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        KinotekoConfig.surfaceColor
                            .overlay(Image(systemName: "film").font(.largeTitle).foregroundColor(.gray))
                    }
                    .frame(width: 240, height: 360)
                    .clipped()
                    .cornerRadius(16)

                    if !item.ratingText.isEmpty {
                        Text(item.ratingText)
                            .font(.caption.bold())
                            .foregroundColor(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(KinotekoConfig.accentLightColor)
                            .cornerRadius(8)
                            .padding(10)
                    }
                }
                Text(item.displayTitle)
                    .font(.callout.weight(.semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .frame(width: 240, alignment: .leading)
                if !item.year.isEmpty {
                    Text(item.year)
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
        }
        .buttonStyle(.card)
    }
}

enum TVBrowseMode { case movies, series }

struct TVGridBrowseView: View {
    let mode: TVBrowseMode
    @State private var items: [TMDBItem] = []
    @State private var page: Int = 1
    @State private var isLoading = false

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 40)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 48) {
                    ForEach(items) { item in
                        TVPosterCard(item: item)
                    }
                }
                .padding(80)

                if !items.isEmpty {
                    Button(isLoading ? "Загрузка..." : "Загрузить ещё") {
                        Task { await loadMore() }
                    }
                    .padding(.bottom, 60)
                }
            }
            .background(KinotekoConfig.backgroundColor.ignoresSafeArea())
            .navigationDestination(for: TMDBItem.self) { TVDetailView(item: $0) }
            .task {
                guard items.isEmpty else { return }
                await loadMore()
            }
        }
    }

    private func loadMore() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let fetched: [TMDBItem]
        if mode == .movies {
            fetched = (try? await KinotekoAPI.shared.fetchPopularMovies(page: page)) ?? []
        } else {
            fetched = (try? await KinotekoAPI.shared.fetchPopularSeries(page: page)) ?? []
        }
        items.append(contentsOf: fetched)
        page += 1
    }
}

struct TVSearchView: View {
    @State private var query: String = ""
    @State private var results: [TMDBItem] = []
    @State private var searchTask: Task<Void, Never>?

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 40)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 48) {
                    ForEach(results) { item in
                        TVPosterCard(item: item)
                    }
                }
                .padding(80)
            }
            .background(KinotekoConfig.backgroundColor.ignoresSafeArea())
            .searchable(text: $query, prompt: "Поиск фильмов и сериалов...")
            .onChange(of: query) { newValue in
                searchTask?.cancel()
                searchTask = Task {
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    guard !Task.isCancelled else { return }
                    let found = (try? await KinotekoAPI.shared.search(query: newValue)) ?? []
                    await MainActor.run { results = found }
                }
            }
            .navigationDestination(for: TMDBItem.self) { TVDetailView(item: $0) }
        }
    }
}

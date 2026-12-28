import Foundation

/// TMDB 客户端：搜索 → 多候选打分 → 取季集（剧名 / 简介 / 剧照 / 时长 / 播出日期）
/// - baseURL 可配代理，避免部分地区直连 api.themoviedb.org 不通
/// - 支持 v3 api_key 与 v4 Read Access Token（Bearer）两种密钥
final class TMDBService {

    static let shared = TMDBService()

    struct Config {
        var baseURL: String = "https://api.themoviedb.org/3"
        var apiKey: String = ""
    }

    var config = Config() {
        didSet {
            if oldValue.baseURL != config.baseURL || oldValue.apiKey != config.apiKey { cache.removeAllObjects() }
        }
    }

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    private let cache = NSCache<NSString, NSData>()
    private let decoder = JSONDecoder()

    // MARK: - DTO

    struct TVResult: Decodable, Identifiable, Hashable {
        let id: Int
        let name: String
        let original_name: String?
        let overview: String?
        let poster_path: String?
        let backdrop_path: String?
        let first_air_date: String?
        let vote_average: Double?
        let popularity: Double?
        let genre_ids: [Int]?

        var year: Int? { first_air_date.flatMap { Int($0.prefix(4)) } }
    }

    private struct SearchResponse: Decodable { let results: [TVResult] }
    private struct SeasonResponse: Decodable { let episodes: [EpisodeDTO]; let season_number: Int? }

    struct TVDetail: Decodable {
        let id: Int
        let name: String
        let overview: String?
        let first_air_date: String?
        let vote_average: Double?
        let poster_path: String?
        let backdrop_path: String?
        let number_of_seasons: Int?
        let number_of_episodes: Int?
        let genres: [GenreDTO]?
        let seasons: [SeasonDTO]?

        var year: Int? { first_air_date.flatMap { Int($0.prefix(4)) } }
    }
    struct GenreDTO: Decodable { let name: String }
    struct SeasonDTO: Decodable { let season_number: Int; let episode_count: Int?; let name: String? }

    private struct ImagesResponse: Decodable { let logos: [LogoDTO]? }
    private struct LogoDTO: Decodable {
        let file_path: String?
        let iso_639_1: String?
        let aspect_ratio: Double?
        let width: Int?
        let height: Int?
        var iso_lang: String? { iso_639_1 }
    }

    private struct EpisodeDTO: Decodable {
        let episode_number: Int
        let name: String?
        let overview: String?
        let still_path: String?
        let air_date: String?
        let runtime: Int?
    }

    enum TMDBError: LocalizedError {
        case missingKey
        case badURL
        case http(Int)
        case noMatch

        var errorDescription: String? {
            switch self {
            case .missingKey: return "未配置 TMDB API Key（设置 → 影视信息 TMDB）"
            case .badURL:     return "TMDB 地址无效"
            case .http(let c): return "TMDB 请求失败（HTTP \(c)）"
            case .noMatch:    return "TMDB 未匹配到对应剧集"
            }
        }
    }

    // MARK: - 搜索

    func searchTV(query: String, year: Int? = nil) async throws -> [TVResult] {
        var q: [URLQueryItem] = [
            .init(name: "query", value: query),
            .init(name: "language", value: "zh-CN"),
            .init(name: "include_adult", value: "false")
        ]
        if let year { q.append(.init(name: "first_air_date_year", value: String(year))) }
        let resp: SearchResponse = try await get("search/tv", query: q)
        return resp.results
    }

    /// 多候选打分后取最优；分数门槛 0.55，拒绝把明显不对的剧硬贴上去
    func bestMatch(query: String, year: Int? = nil, altTitles: [String] = []) async throws -> TVResult? {
        var pool: [TVResult] = []
        var seen = Set<Int>()
        for q in ([query] + altTitles).filter({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
            let results = (try? await searchTV(query: q, year: year)) ?? []
            for r in results where seen.insert(r.id).inserted { pool.append(r) }
        }
        if pool.isEmpty, year != nil {
            let results = (try? await searchTV(query: query, year: nil)) ?? []
            for r in results where seen.insert(r.id).inserted { pool.append(r) }
        }
        let scored = pool.map { (tv: $0, score: Self.score(query: query, year: year, result: $0)) }
            .sorted { $0.score > $1.score }
        guard let best = scored.first, best.score >= 0.55 else { return nil }
        return best.tv
    }

    /// 候选打分：片名相似度 0.7 + 年份匹配 0.2 + 热度/评分 0.1
    static func score(query: String, year: Int?, result r: TVResult) -> Double {
        let norm: (String) -> String = { s in
            s.lowercased()
                .replacingOccurrences(of: #"[\s·:：\-—_.·・'’!！?？,，()（）\[\]【】第季全集完结]"#, with: "", options: .regularExpression)
        }
        let q = norm(query)
        guard !q.isEmpty else { return 0 }
        let names = [r.name, r.original_name ?? ""].map(norm).filter { !$0.isEmpty }
        var titleScore = 0.0
        for n in names {
            if n == q { titleScore = max(titleScore, 1.0); continue }
            if n.hasPrefix(q) || q.hasPrefix(n) {
                let ratio = Double(min(n.count, q.count)) / Double(max(n.count, q.count))
                titleScore = max(titleScore, 0.75 + 0.25 * ratio)
                continue
            }
            if n.contains(q) || q.contains(n) {
                let ratio = Double(min(n.count, q.count)) / Double(max(n.count, q.count))
                titleScore = max(titleScore, 0.55 + 0.35 * ratio)
                continue
            }
            // 字符二元组 Dice 系数
            let a = Set(zip(q, q.dropFirst()).map { String([$0.0, $0.1]) })
            let b = Set(zip(n, n.dropFirst()).map { String([$0.0, $0.1]) })
            if !a.isEmpty && !b.isEmpty {
                let inter = a.intersection(b).count
                titleScore = max(titleScore, 0.5 * Double(2 * inter) / Double(a.count + b.count))
            }
        }
        var yearScore = 0.5
        if let y = year, let ry = r.year {
            let d = abs(y - ry)
            yearScore = d == 0 ? 1.0 : (d == 1 ? 0.6 : 0.0)
        }
        let pop = min(1.0, (r.popularity ?? 0) / 200.0)
        let rating = min(1.0, (r.vote_average ?? 0) / 10.0)
        return titleScore * 0.7 + yearScore * 0.2 + (pop * 0.6 + rating * 0.4) * 0.1
    }

    // MARK: - 季集

    /// 拉取某一季的全部集（TMDB 按集号升序返回）
    func episodes(tvID: Int, season: Int = 1) async throws -> [Episode] {
        let resp: SeasonResponse = try await get("tv/\(tvID)/season/\(season)",
                                                 query: [.init(name: "language", value: "zh-CN")])
        return resp.episodes
            .sorted { $0.episode_number < $1.episode_number }
            .map { e in
                Episode(number: e.episode_number,
                        title: (e.name?.isEmpty == false) ? e.name! : "第\(e.episode_number)集",
                        overview: e.overview ?? "",
                        still: Self.imageURL(e.still_path, size: "w500"),
                        runtime: e.runtime,
                        airDate: e.air_date,
                        rawName: nil,
                        playURL: nil)
            }
    }

    /// 把 TMDB 刮削结果合并进源里的集：按集号匹配，补剧名/简介/剧照/时长/播出日期，保留 rawName 与 playURL
    /// - 缺剧照：用剧照 → 剧集背景图 → 整剧背景图逐级兜底，绝不留空白
    /// - 缺简介：用整剧简介兜底；缺集名：用「第 N 集」
    static func merge(rawFiles: [RawFile], tmdbEpisodes: [Episode], season: Int = 1,
                      fallbackStill: String? = nil, fallbackOverview: String? = nil) -> [Episode] {
        let sorted = EpisodeTitleParser.sort(rawFiles)
        let byNumber = Dictionary(tmdbEpisodes.map { ($0.number, $0) }, uniquingKeysWith: { a, _ in a })
        var out: [Episode] = []
        var cursor = 1
        for item in sorted {
            let num = item.episode ?? cursor
            cursor = max(cursor, num) + (item.episode == nil ? 1 : 0)
            if let t = byNumber[num] {
                var ep = t
                ep.rawName = item.raw.name
                ep.playURL = item.raw.url.isEmpty ? nil : item.raw.url
                if ep.still == nil { ep.still = fallbackStill }
                if ep.overview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ep.overview = fallbackOverview ?? ""
                }
                if ep.title.trimmingCharacters(in: .whitespaces).isEmpty { ep.title = "第\(num)集" }
                out.append(ep)
            } else {
                let clean = item.parsed.cleanTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                out.append(Episode(number: num,
                                   title: clean.isEmpty ? "第\(num)集" : clean,
                                   overview: fallbackOverview ?? "",
                                   still: fallbackStill,
                                   runtime: nil,
                                   airDate: nil,
                                   rawName: item.raw.name,
                                   playURL: item.raw.url.isEmpty ? nil : item.raw.url))
            }
        }
        return out.sorted { $0.number < $1.number }
    }

    // MARK: - 详情 / 剧名 LOGO

    /// 剧集详情（概要、评分、背景图、季列表）
    func detail(tvID: Int) async throws -> TVDetail {
        try await get("tv/\(tvID)", query: [.init(name: "language", value: "zh-CN")])
    }

    /// TMDB 剧名 LOGO：优先简体中文、其次英文、最后无语言；取横向宽幅里最宽的一张（≤ 6 倍宽度）
    func logoURL(tvID: Int) async throws -> String? {
        let resp: ImagesResponse = try await get("tv/\(tvID)/images",
            query: [.init(name: "include_image_language", value: "zh,en,null")])
        let logos = (resp.logos ?? []).filter { ($0.file_path ?? "").isEmpty == false }
        guard !logos.isEmpty else { return nil }
        func ranked(_ lang: String?) -> [LogoDTO] {
            logos.filter { $0.iso_lang == lang }
                 .filter { ($0.aspect_ratio ?? 2.0) >= 1.4 }
                 .sorted { ($0.width ?? 0) > ($1.width ?? 0) }
        }
        let pick = ranked("zh").first ?? ranked("en").first ?? ranked(nil).first
            ?? logos.filter { $0.iso_lang == "zh" }.first
            ?? logos.sorted { ($0.width ?? 0) > ($1.width ?? 0) }.first
        return Self.imageURL(pick?.file_path, size: "w780")
    }

    /// 一条龙刮削：匹配 → 详情 → LOGO → 逐集，全部并发；返回合并后的结果
    struct ScrapeResult {
        var tvID: Int
        var detail: TVDetail
        var logo: String?
        var backdrop: String?
        var episodes: [Episode]
        var rawEpisodes: [Episode]   // 纯 TMDB 逐集（未合并原始文件名），切换选源时可本地重算
        var tmdbCount: Int
    }

    func scrape(query: String, year: Int?, altTitles: [String] = [], rawFiles: [RawFile],
                knownTV: TVDetail? = nil, fallbackBackdrop: String? = nil,
                forcedImage: String? = nil, season: Int = 1) async throws -> ScrapeResult {
        let tv: TVResult
        let detail: TVDetail
        if let knownTV {
            detail = knownTV
            tv = TVResult(id: knownTV.id, name: knownTV.name, original_name: nil, overview: knownTV.overview,
                          poster_path: knownTV.poster_path, backdrop_path: knownTV.backdrop_path,
                          first_air_date: knownTV.first_air_date, vote_average: knownTV.vote_average,
                          popularity: 0, genre_ids: nil)
        } else {
            guard let m = try await bestMatch(query: query, year: year, altTitles: altTitles) else {
                throw TMDBError.noMatch
            }
            tv = m
            detail = try await self.detail(tvID: m.id)
        }
        let tvID = tv.id
        // 并发：LOGO + 逐集
        async let logoTask: String? = try? await logoURL(tvID: tvID)
        async let epsTask: [Episode] = ((try? await episodes(tvID: tvID, season: season)) ?? [])
        let logo = await logoTask
        let tmdbEps = await epsTask

        let backdrop = Self.imageURL(detail.backdrop_path, size: "w1280")
            ?? fallbackBackdrop ?? forcedImage ?? Self.imageURL(detail.poster_path, size: "w780")
        let stillFallback = backdrop ?? fallbackBackdrop
        let raw = rawFiles.isEmpty ? Self.syntheticRawFiles(count: max(detail.number_of_episodes ?? tmdbEps.count, tmdbEps.count)) : rawFiles
        let merged = Self.merge(rawFiles: raw, tmdbEpisodes: tmdbEps, season: season,
                                fallbackStill: stillFallback, fallbackOverview: detail.overview)
        return ScrapeResult(tvID: tv.id, detail: detail, logo: logo, backdrop: backdrop,
                            episodes: merged, rawEpisodes: tmdbEps, tmdbCount: tmdbEps.count)
    }

    /// TMDB 完全没有逐集信息时，用总集数生成占位集（剧名用「第 N 集」，剧照用背景图兜底）
    static func syntheticRawFiles(count: Int) -> [RawFile] {
        (1...max(1, count)).map { RawFile(name: String(format: "第%02d集", $0), url: "", size: nil) }
    }

    // MARK: - 图片

    static func imageURL(_ path: String?, size: String = "w500") -> String? {
        guard let path, !path.isEmpty else { return nil }
        if path.hasPrefix("http") { return path }
        return "https://image.tmdb.org/t/p/\(size)\(path.hasPrefix("/") ? "" : "/")\(path)"
    }

    // MARK: - 网络

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem]) async throws -> T {
        let key = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw TMDBError.missingKey }
        let base = config.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard var comps = URLComponents(string: base + "/" + path) else { throw TMDBError.badURL }
        var items = query
        let isBearer = key.hasPrefix("eyJ")
        if !isBearer { items.append(.init(name: "api_key", value: key)) }
        comps.queryItems = items
        guard let url = comps.url else { throw TMDBError.badURL }

        // 简单内存缓存：同一 URL 短时间内只打一次（搜索/换季反复调用时提速）
        let cacheKey = url.absoluteString
        if let hit = cache.object(forKey: cacheKey as NSString) {
            return try decoder.decode(T.self, from: hit as Data)
        }

        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if isBearer { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw TMDBError.badURL }
        guard (200..<300).contains(http.statusCode) else { throw TMDBError.http(http.statusCode) }
        cache.setObject(data as NSData, forKey: cacheKey as NSString)
        return try decoder.decode(T.self, from: data)
    }
}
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
        didSet { cache.removeAll() }
    }

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    private var cache: [String: Data] = [:]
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
    private struct SeasonResponse: Decodable { let episodes: [EpisodeDTO] }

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
    static func merge(rawFiles: [RawFile], tmdbEpisodes: [Episode], season: Int = 1) -> [Episode] {
        let sorted = EpisodeTitleParser.sort(rawFiles)
        let byNumber = Dictionary(uniqueKeysWithValues: tmdbEpisodes.map { ($0.number, $0) })
        var out: [Episode] = []
        var cursor = 1
        for item in sorted {
            let num = item.episode ?? cursor
            cursor = max(cursor, num) + (item.episode == nil ? 1 : 0)
            if let t = byNumber[num] {
                var ep = t
                ep.rawName = item.raw.name
                ep.playURL = item.raw.url
                out.append(ep)
            } else {
                out.append(Episode(number: num,
                                   title: item.parsed.cleanTitle.isEmpty ? "第\(num)集" : item.parsed.cleanTitle,
                                   overview: "",
                                   still: nil,
                                   runtime: nil,
                                   airDate: nil,
                                   rawName: item.raw.name,
                                   playURL: item.raw.url))
            }
        }
        return out.sorted { $0.number < $1.number }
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
        if let hit = cache[cacheKey] {
            return try decoder.decode(T.self, from: hit)
        }

        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if isBearer { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw TMDBError.badURL }
        guard (200..<300).contains(http.statusCode) else { throw TMDBError.http(http.statusCode) }
        cache[cacheKey] = data
        return try decoder.decode(T.self, from: data)
    }
}
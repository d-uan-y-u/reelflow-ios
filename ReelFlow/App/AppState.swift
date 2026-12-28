import SwiftUI
import Combine

enum AppTab: Hashable, CaseIterable {
    case home, discover, mine, settings

    var title: String {
        switch self {
        case .home: return "首页"
        case .discover: return "发现"
        case .mine: return "我的"
        case .settings: return "设置"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .discover: return "safari.fill"
        case .mine: return "person.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

extension SiteSource {
    /// 默认源：内置你提供的猫爪站点包（CatPaw websiteBundle），其余为示例占位源
    static let defaults: [SiteSource] = [
        SiteSource(id: "catpaw", name: "「盘」猫爪站点包",
                   url: "https://woleigedouer:woleigedouer@catpaw.douer.me/index.js.md5",
                   enabled: true, tags: ["CatPaw", "真实源"]),
        SiteSource(id: "wn", name: "「盘」玩偶（示例）", url: "https://9280.kstore.vip/cat/index.js.md5",
                   enabled: false, tags: ["示例"]),
        SiteSource(id: "dd", name: "「盘」多多（示例）", url: "https://duoduo.example.com/api/t4",
                   enabled: false, tags: ["示例"])
    ]
}

/// 全局状态：标签路由、详情推入、播放器、设置与源（全部 UserDefaults 持久化）
@MainActor
final class AppState: ObservableObject {

    // 路由
    @Published var tab: AppTab = .home
    @Published var showDetail: Bool = false
    @Published var detailItem: MediaItem?

    // 设置 / 源
    @Published var settings: AppSettings = AppState.loadSettings() {
        didSet { saveSettings() }
    }
    @Published var sites: [SiteSource] = AppState.loadSites() {
        didSet { saveSites() }
    }

    // TMDB 刮削缓存（内存：按条目 id 缓存，避免重复匹配）
    private var scrapeCache: [String: TMDBService.ScrapeResult] = [:]

    // 演示链路的选集状态
    @Published var episodes: [Episode] = []
    @Published var sources: [PlaySource] = []
    @Published var selectedSourceID: String?
    @Published var selectedEpisode: Episode?

    private static let settingsKey = "reelflow.settings.v2"
    private static let sitesKey = "reelflow.sites.v2"

    var tmdb: TMDBService {
        get {
            let base: String
            if !settings.tmdbProxy.trimmingCharacters(in: .whitespaces).isEmpty {
                base = settings.tmdbProxy.trimmingCharacters(in: .whitespaces)
            } else if !settings.tmdbBaseURL.trimmingCharacters(in: .whitespaces).isEmpty {
                base = settings.tmdbBaseURL.trimmingCharacters(in: .whitespaces)
            } else {
                base = AppSettings.defaultTMDBBase
            }
            TMDBService.shared.config = .init(baseURL: base, apiKey: settings.tmdbAPIKey.trimmingCharacters(in: .whitespacesAndNewlines))
            return TMDBService.shared
        }
    }

    func openDetail(_ item: MediaItem) {
        detailItem = item
        withAnimation(Theme.easeIOS) { showDetail = true }
    }

    func closeDetail() {
        withAnimation(Theme.easeIOS) { showDetail = false }
    }

    // MARK: - TMDB 刮削（带内存缓存）

    func cachedScrape(for item: MediaItem) -> TMDBService.ScrapeResult? {
        scrapeCache[item.id]
    }

    func storeScrape(_ result: TMDBService.ScrapeResult, for item: MediaItem) {
        scrapeCache[item.id] = result
    }

    func clearScrapeCache() {
        scrapeCache.removeAll()
    }

    // MARK: - 站源管理

    func addSite(_ site: SiteSource) {
        var s = site
        s.enabled = true
        sites.append(s)
    }

    func updateSite(id: String, mutate: (inout SiteSource) -> Void) {
        guard let i = sites.firstIndex(where: { $0.id == id }) else { return }
        mutate(&sites[i])
    }

    func deleteSite(id: String) {
        sites.removeAll { $0.id == id }
    }

    // MARK: - 持久化

    private static func loadSettings() -> AppSettings {
        guard let data = UserDefaults.standard.data(forKey: settingsKey),
              var s = try? JSONDecoder().decode(AppSettings.self, from: data) else { return AppSettings() }
        if s.tmdbBaseURL.isEmpty { s.tmdbBaseURL = AppSettings.defaultTMDBBase }
        if s.tmdbAPIKey.isEmpty { s.tmdbAPIKey = AppSettings.defaultTMDBKey }
        return s
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.settingsKey)
        }
    }

    private static func loadSites() -> [SiteSource] {
        guard let data = UserDefaults.standard.data(forKey: sitesKey),
              let list = try? JSONDecoder().decode([SiteSource].self, from: data),
              !list.isEmpty else { return SiteSource.defaults }
        return list
    }

    private func saveSites() {
        if let data = try? JSONEncoder().encode(sites) {
            UserDefaults.standard.set(data, forKey: Self.sitesKey)
        }
    }
}
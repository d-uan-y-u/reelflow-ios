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
    /// 默认源（与预览一致，后续在「站源管理」里增删/导入）
    static let defaults: [SiteSource] = [
        SiteSource(id: "wn", name: "「盘」玩偶", url: "https://9280.kstore.vip/cat/index.js.md5",
                   enabled: true, tags: ["电影天堂", "剧集仓", "动漫屋"]),
        SiteSource(id: "mn", name: "「盘」木偶", url: "https://muou.example.com/cat/index.js.md5",
                   enabled: true, tags: ["4K 专区", "HDR 高码", "动漫"]),
        SiteSource(id: "dd", name: "「盘」多多", url: "https://duoduo.example.com/api/t4",
                   enabled: true, tags: ["网盘合集", "短剧"]),
        SiteSource(id: "og", name: "「盘」欧歌", url: "https://oge.example.com/cat/index.config.js",
                   enabled: true, tags: ["电影", "剧集", "综艺", "纪录片"]),
        SiteSource(id: "qk", name: "「盘」夸克", url: "https://quark.example.com/cat/index.js.md5",
                   enabled: false, tags: ["夸克网盘", "4K"])
    ]
}

/// 全局状态：标签路由、详情推入、播放器、设置与源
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
    @Published var sites: [SiteSource] = SiteSource.defaults

    // 临时演示数据（后续接猫源/TMDB 真实数据）
    @Published var episodes: [Episode] = []
    @Published var sources: [PlaySource] = []
    @Published var selectedSourceID: String?
    @Published var selectedEpisode: Episode?

    private static let settingsKey = "reelflow.settings.v1"

    var tmdb: TMDBService {
        get {
            TMDBService.shared.config = .init(
                baseURL: settings.tmdbBaseURL.isEmpty ? "https://api.themoviedb.org/3" : settings.tmdbBaseURL,
                apiKey: settings.tmdbAPIKey
            )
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

    // MARK: - 设置持久化

    private static func loadSettings() -> AppSettings {
        guard let data = UserDefaults.standard.data(forKey: settingsKey),
              let s = try? JSONDecoder().decode(AppSettings.self, from: data) else { return AppSettings() }
        return s
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.settingsKey)
        }
    }
}
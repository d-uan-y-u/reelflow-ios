import Foundation

// MARK: - 影视条目（首页 / 发现 / 搜索 / 收藏 / 历史）

struct MediaItem: Identifiable, Codable, Hashable {
    let id: String                 // 内部 id（源+vod id 或 tmdb id）
    var title: String
    var subtitle: String?          // 2026 · 古装 · 45 分钟
    var year: Int?
    var region: String?
    var genres: [String] = []
    var rating: Double?
    var poster: String?            // 竖版海报 URL
    var backdrop: String?          // 横版剧照 URL
    var overview: String?          // 简介
    var episodeCount: Int?
    var badge: String?             // “正在热映 / 豆瓣高分”
    var tmdbID: Int?
    var tmdbSeason: Int?
    var logo: String?              // TMDB 剧名 LOGO（透明 PNG）
    var backdropFallback: String?  // 缺图时的兜底背景图（TMDB backdrop / 自定义背景）
}

// MARK: - 集（TMDB 刮削后的呈现：剧名 + 简介 + 剧照 + 时长 + 播出日期）

struct Episode: Identifiable, Codable, Hashable {
    var id: Int { number }
    let number: Int                 // 集号（1 起）
    var title: String               // TMDB 剧集名
    var overview: String            // TMDB 简介
    var still: String?              // TMDB 剧照 URL
    var runtime: Int?               // 分钟
    var airDate: String?            // yyyy-MM-dd
    var rawName: String?            // 源里的原始文件名（用于「原文件名」对比）
    var playURL: String?            // 解析后的播放地址
    var progress: Double = 0        // 0...1
}

// MARK: - 播放资源（详情页上排选源胶囊）

struct PlaySource: Identifiable, Codable, Hashable {
    let id: String
    var name: String                // 例：「盘」木偶
    var siteKey: String             // 站点（夸克 / UC / 百度 / 玩偶）
    var variants: [PlayVariant]     // 同名资源的不同码率/版本（如 HDR.Vivid 高码）
}

struct PlayVariant: Identifiable, Codable, Hashable {
    let id: String
    var label: String               // HDR.Vivid 高码
    var quality: String?            // 4K / 1080P
    var files: [RawFile]            // 该线路下的原始文件列表（乱序未识别）
}

/// 源返回的一条原始文件（乱标题，如 `Yunchun& 39;s.Vengeance.2026.S01E01.2160p...`、`1零11零2103`）
struct RawFile: Codable, Hashable {
    var name: String
    var url: String
    var size: String?
}

// MARK: - 猫源站点配置

struct SiteSource: Identifiable, Codable, Hashable {
    let id: String
    var name: String                // 「盘」玩偶
    var url: String                 // https://xxx/cat/index.js.md5
    var enabled: Bool = true
    var tags: [String] = []         // 电影天堂 / 剧集仓 / 动漫屋
    var md5: String?
    var api: String?                // 脚本内置 api 字段（JS 里返回）
    var script: String?             // 本地缓存下来的脚本正文
    var lastStatus: String?         // 最近一次校验/检测结果（展示用）
}

// MARK: - 设置（UserDefaults 持久化）

struct AppSettings: Codable {
    static let defaultTMDBKey = "a8fabf81677bd6dd31da04b4471a171d"
    static let defaultTMDBBase = "https://api.tmdb.org/3"

    var tmdbAPIKey: String = AppSettings.defaultTMDBKey   // v3 key 或 v4 Bearer（二选一）
    var tmdbBaseURL: String = AppSettings.defaultTMDBBase
    var tmdbProxy: String = ""                // 可选：自建代理前缀
    var defaultPlayer: String = "AVPlayer"    // AVPlayer / mpv
    var autoplayNext: Bool = true
    var cacheMinutes: Int = 15                // 播放缓存时长（分钟）；0 表示整集
    var smoothSeek: Bool = true               // 缓存区拖动零容差即时定位
    var forceBackdropFallback: Bool = true    // TMDB 缺图时用背景图兜底
    var aiBaseURL: String = ""
    var aiKey: String = ""
    var aiModel: String = ""
    var danmakuEnabled: Bool = true
    var theme: String = "暗色 · 跟随系统"
}
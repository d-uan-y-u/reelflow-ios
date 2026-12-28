import Foundation

/// 与预览稿一致的演示数据（《云初令》）。原生接入猫源 + TMDB 后由真实刮削结果替换，
/// 这里保证「详情页 / 播放页 / 选集抽屉 / AI 清洗」在没有网络和密钥时也能跑通 UI 验收。
enum SampleData {

    // MARK: - 图片（预览已托管的素材，原生上线后走 TMDB image.tmdb.org）
    static let poster    = "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/M8sRbznzDook0CxyjRzcvMIyn5c"
    static let stills: [String] = [
        "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/IWOoblQ7Honw25x6RQsczUqfnsb",
        "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/BzU4bUJGZoERFixGSEdc6KOVnqb",
        "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/ISD2b2BD4oevFrxULbycHqPnngh",
        "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/T19mbLhvAoDKLHxleZ2cuVSonTh",
        "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/OhzAb2alkoNcWxxLhO0cNLSunOe"
    ]
    static let posterFanhua = "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/PFlnbwjWQoJay1xyjgGc3yZSnzg"
    static let posterQYN    = "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/TdUGbV6NlovZqjxAiKSc7Yx2nNf"
    static let posterYFX    = "https://media.doubao.com/space/api/box/stream/download/all_by_mount_point/TbvRbM0i1oA3xhxCTO9cj0LCnSe"

    // MARK: - 条目
    static let yunChuLing = MediaItem(
        id: "yunchuling",
        title: "云初令",
        subtitle: "2026 · 中国大陆 · 古装 · 45 分钟",
        year: 2026,
        region: "中国大陆",
        genres: ["古装", "权谋", "重生"],
        rating: 6.3,
        poster: poster,
        backdrop: stills[0],
        overview: "改编自番茄小说作者朝云紫的作品《云初令》。前世，勋贵之女云初下嫁寒门，为夫君筹谋、为夫家遮风挡雨，却换来背叛毒杀与满门血祭。她发誓，若有来生，必让背叛者尝尽百倍之苦。",
        episodeCount: 24,
        badge: "正在热映",
        tmdbID: 0,
        tmdbSeason: 1
    )

    static let fanhua = MediaItem(id: "fanhua", title: "繁花", subtitle: "2023 · 年代 · 30 集", year: 2023,
                                  region: "中国大陆", genres: ["年代", "商战"], rating: 8.7,
                                  poster: posterFanhua, backdrop: posterFanhua, overview: "九十年代上海，阿宝在时代浪潮里的浮沉往事。",
                                  episodeCount: 30, badge: "豆瓣高分", tmdbID: 0, tmdbSeason: 1)
    static let qyn2 = MediaItem(id: "qyn2", title: "庆余年 第二季", subtitle: "2024 · 古装 · 36 集", year: 2024,
                                region: "中国大陆", genres: ["古装", "权谋"], rating: 8.1,
                                poster: posterQYN, backdrop: posterQYN, overview: "范闲假死之后重返京都，新的棋局再度展开。",
                                episodeCount: 36, badge: nil, tmdbID: 0, tmdbSeason: 2)
    static let yufengxing = MediaItem(id: "yfx", title: "与凤行", subtitle: "2024 · 仙侠 · 39 集", year: 2024,
                                      region: "中国大陆", genres: ["仙侠", "奇幻"], rating: 7.2,
                                      poster: posterYFX, backdrop: posterYFX, overview: "灵界碧苍王沈璃与上古神君行止的命定相逢。",
                                      episodeCount: 39, badge: nil, tmdbID: 0, tmdbSeason: 1)

    // MARK: - 24 集（TMDB 刮削后的呈现：剧名 + 简介）
    static let episodeTitles: [(String, String)] = [
        ("血色重生", "满门血祭之夜，云初含恨而终；再睁眼，她竟回到出嫁之前。"),
        ("退婚之局", "云初当众撕毁婚约，寒门夫家颜面尽失，前世棋局就此翻开新页。"),
        ("入府", "云初以退为进入主楚府，一句温言让满院下人噤声。"),
        ("旧人来信", "前世害她的心腹再度现身，云初将计就计，静待对方落子。"),
        ("灯下对弈", "楚翊深夜试探，二人隔灯对坐，言辞之间暗藏杀机。"),
        ("药引", "一剂安神药牵出府中多年旧案，药渣里藏着不肯说的秘密。"),
        ("寿宴风波", "寿宴之上，一份意味深长的「贺礼」让满座宾客变了脸色。"),
        ("账册", "库房账册失窃，云初却早在三日之前就备好了另一份副本。"),
        ("雪夜", "雪夜遇刺，楚翊出手相救，两人之间第一次有了真正的信任。"),
        ("内鬼", "线索直指贴身丫鬟，云初含泪设局，只为逼出幕后之人。"),
        ("反间", "一封伪造的书信送入敌营，对手自乱阵脚，先动了手。"),
        ("春宴", "宫宴献艺，云初借一曲惊动朝局，也惊动了帘后的那个人。"),
        ("密旨", "一道密旨送抵楚府，风光之下，风暴已至门前。"),
        ("旧案重提", "云初击鼓状告旧案，满座哗然，堂上无人敢应。"),
        ("证人", "关键证人终于在堂前现身，却在开口的一瞬翻供。"),
        ("对峙", "云初与仇人当面对质，一句一句，字字诛心。"),
        ("暗河", "深夜密会，棋盘背后似乎还有另一只推手。"),
        ("破局", "以退为进，云初弃子争先，硬生生劈开一条活路。"),
        ("收网", "多年布局一朝收网，满城风雨，人心惶惶。"),
        ("血债", "旧仇浮现，云初亲手了结背叛者，血债终须血偿。"),
        ("变故", "宫中骤变，楚翊身陷囹圄，云初独自撑起残局。"),
        ("劫狱", "云初孤身布局，夜闯天牢，火光映红了半座城。"),
        ("清君侧", "朝堂之上，真相大白于天下，尘埃终于落定。"),
        ("云开", "云散月明，云初终于不再为任何人而活，只为自己。")
    ]

    /// 源里的原始乱标题（与预览完全一致，覆盖各种命名风格）
    static let rawNames: [String] = [
        "Yunchu& 39;s.Vengeance.2026.S01E01.2160p.IQ.WEB-DL.H265.DDP5.1 [1.68GB]",
        "Yunchu& 39;s.Vengeance.2026.S01E02.2160p.IQ.WEB-DL.H265.DDP5.1 [1.46GB]",
        "云初令 第03集 1080P HDR.mp4",
        "04-云初令-4K.mp4",
        "【高清】云初令.EP05.mp4",
        "云初令 06 无水印",
        "YCL.2026.EP07.2160p.mkv",
        "云初令 第八集",
        "09.mp4",
        "云初令 第10集 抢先版",
        "Yunchu& 39;s.Vengeance.2026.S01E11.2160p.IQ.WEB-DL.H265.DDP5.1",
        "云初令 12.mp4",
        "云初令 13集 4K",
        "【云初令】EP14 2160p.mkv",
        "YCL.S01E15.1080p.mp4",
        "云初令 第十六集",
        "17 云初令 无水印",
        "Yunchu& 39;s.Vengeance.2026.S01E18.2160p.IQ.WEB-DL",
        "云初令 第19集.mp4",
        "20-云初令-HDR.Vivid.mp4",
        "云初令 第21集 独家",
        "YCL.EP22.4K.HDR.mp4",
        "云初令 第23集 1080P.mp4",
        "Yunchu& 39;s.Vengeance.2026.S01E24.2160p.IQ.WEB-DL.H265.DDP5.1 [1.52GB]"
    ]

    static func still(_ index: Int) -> String { stills[index % stills.count] }

    /// 24 集默认样片（TMDB 剧名/简介/剧照 + 原始文件名）
    static var episodes: [Episode] {
        (0..<24).map { i in
            let pair = episodeTitles[i]
            return Episode(number: i + 1,
                           title: pair.0,
                           overview: pair.1,
                           still: still(i),
                           runtime: 45,
                           airDate: String(format: "2026-12-%02d", (i % 24) + 1),
                           rawName: rawNames[i],
                           playURL: nil)
        }
    }

    /// 详情页「播放资源」上排：5 个选源，每个选源下有 1~3 个同源变体（与预览一致）
    static var playSources: [PlaySource] {
        let files: [RawFile] = rawNames.enumerated().map { i, n in
            RawFile(name: n, url: "sample://episode/\(i + 1)", size: nil)
        }
        func makeSource(_ id: String, _ name: String, _ site: String, variants: [String]) -> PlaySource {
            PlaySource(id: id, name: name, siteKey: site, variants: variants.enumerated().map { idx, label in
                PlayVariant(id: "\(id)-v\(idx)", label: label, quality: idx == 0 ? nil : "HDR.Vivid 高码", files: files)
            })
        }
        return [
            makeSource("wn", "「盘」玩偶", "夸克", variants: ["玩偶", "HDR.Vivid 高码"]),
            makeSource("mn", "「盘」木偶", "夸克", variants: ["木偶", "HDR.Vivid 高码"]),
            makeSource("dd", "「盘」多多", "UC", variants: ["多多"]),
            makeSource("og", "「盘」欧歌", "百度", variants: ["欧歌", "4K 高码", "HDR.Vivid 高码"]),
            makeSource("gn", "「盘」光年", "夸克", variants: ["光年", "4K 高码"])
        ]
    }
}
import SwiftUI

/// 首页（对应预览 `#page-home`）
struct HomeView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                HomeHeroCarousel(items: HeroItem.all) { item in
                    if item.isMain { app.openDetail(SampleData.yunChuLing) }
                    else { ToastCenter.shared.show("「\(item.title)」· 预览仅演示《云初令》链路") }
                }
                continueWatching
                highRated
                hotSeries
            }
            .padding(.bottom, 122)
        }
        .ignoresSafeArea(edges: .top)
        .scrollClipDisabled()
    }

    // MARK: - 继续观看

    private var continueWatching: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "继续观看", more: "全部") { app.tab = .mine }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ContinueCard(title: "云初令 · 第03集 入府", progress: 0.28, time: "45:10", image: SampleData.stills[0]) {
                        app.openDetail(SampleData.yunChuLing)
                    }
                    ContinueCard(title: "繁花 · 第01集", progress: 0.62, time: "47:20", image: SampleData.posterFanhua) {
                        ToastCenter.shared.show("「繁花」· 预览仅演示《云初令》链路")
                    }
                    ContinueCard(title: "庆余年 第二季 · 第07集", progress: 0.45, time: "18:02", image: SampleData.posterQYN) {
                        ToastCenter.shared.show("「庆余年 第二季」· 预览仅演示《云初令》链路")
                    }
                }
                .padding(.horizontal, Theme.Gap.pageH)
            }
        }
    }

    // MARK: - 豆瓣高分 / 热门剧集

    private var highRated: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "豆瓣高分", more: "更多") { ToastCenter.shared.show("豆瓣高分片单") }
            miniRow([SampleData.fanhua, SampleData.qyn2, SampleData.yufengxing, SampleData.yunChuLing], suffix: { "豆瓣 \(String(format: "%.1f", $0.rating ?? 0))" })
        }
    }

    private var hotSeries: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "热门剧集", more: "更多") { ToastCenter.shared.show("热门剧集片单") }
            miniRow([SampleData.yunChuLing, SampleData.yufengxing, SampleData.fanhua, SampleData.qyn2], suffix: { "全\($0.episodeCount ?? 0)集" })
        }
    }

    private func miniRow(_ items: [MediaItem], suffix: @escaping (MediaItem) -> String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(items) { item in
                    Button {
                        if item.id == SampleData.yunChuLing.id { app.openDetail(item) }
                        else { ToastCenter.shared.show("「\(item.title)」· 预览仅演示《云初令》链路") }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            RemoteImage(url: item.poster)
                                .frame(width: 104, height: 150)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line, lineWidth: 1))
                            Text(item.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                            Text("\(item.year ?? 0) · \(suffix(item))").font(.system(size: 11)).foregroundStyle(Theme.text3).lineLimit(1)
                        }
                        .frame(width: 104, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.Gap.pageH)
        }
    }
}

// MARK: - 子组件

struct SectionHeader: View {
    let title: String
    var more: String? = nil
    var action: () -> Void = {}

    var body: some View {
        HStack {
            Text(title).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.text)
            Spacer()
            if let more {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(more).font(.system(size: 12.5))
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(Theme.text3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }
}

private struct ContinueCard: View {
    let title: String
    let progress: Double
    let time: String
    let image: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                RemoteImage(url: image)
                LinearGradient(colors: [.clear, Color.black.opacity(0.8)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .trailing, spacing: 0) {
                    HStack {
                        Spacer()
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.black.opacity(0.45)))
                            .padding(8)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                        Text("已看 \(Int(progress * 100))% · \(time)").font(.system(size: 10.5)).foregroundStyle(Theme.text2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
                }
                VStack {
                    Spacer()
                    GeometryReader { g in
                        Capsule().fill(Theme.red).frame(width: g.size.width * progress, height: 3)
                    }
                    .frame(height: 3)
                }
            }
            .frame(width: 210, height: 126)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
// MARK: - 首页顶部：电影感竖版海报 Hero（对齐正版首页形式）
// 整屏竖版海报贴顶铺满 → 底部渐隐到页面底色 → 居中叠层：改编说明 / 白底胶囊 / 超大剧名 /
// 年份·地区·类型·主演 / 豆瓣评分 / 多源聚合 / 玻璃「查看详情并搜源」/ 白色圆点分页

struct HeroItem: Identifiable {
    let id: String
    let poster: String
    let descPrefix: String
    let descAuthor: String
    let descSuffix: String
    let pill: String
    let title: String
    let sub: String
    let rating: String
    let ratingCount: String
    let platforms: String
    let isMain: Bool

    static let all: [HeroItem] = [
        HeroItem(id: "ycl", poster: SampleData.poster,
                 descPrefix: "改编自番茄小说作者", descAuthor: "朝云紫", descSuffix: "作品《云初令》",
                 pill: "古装权谋 · 重生大剧", title: "云初令",
                 sub: "2026 / 中国大陆 / 古装 / 虞书欣 / 张云龙",
                 rating: "6.3", ratingCount: "88,587 人评价",
                 platforms: "玩偶 | 木偶 | 多多 | 欧歌", isMain: true),
        HeroItem(id: "fh", poster: SampleData.posterFanhua,
                 descPrefix: "改编自", descAuthor: "金宇澄", descSuffix: "同名长篇小说《繁花》",
                 pill: "年代商战 · 沪上风云", title: "繁花",
                 sub: "2023 / 中国大陆 / 年代 / 胡歌 / 马伊琍",
                 rating: "8.7", ratingCount: "46.2 万人评价",
                 platforms: "玩偶 | 木偶 | 欧歌", isMain: false),
        HeroItem(id: "qyn2", poster: SampleData.posterQYN,
                 descPrefix: "改编自", descAuthor: "猫腻", descSuffix: "同名小说《庆余年》",
                 pill: "古装权谋 · 年度爆款", title: "庆余年 第二季",
                 sub: "2024 / 中国大陆 / 古装 / 张若昀 / 李沁",
                 rating: "8.1", ratingCount: "38.4 万人评价",
                 platforms: "玩偶 | 木偶 | 多多 | 欧歌", isMain: false),
        HeroItem(id: "yfx", poster: SampleData.posterYFX,
                 descPrefix: "改编自", descAuthor: "九鹭非香", descSuffix: "小说《本王在此》",
                 pill: "仙侠奇幻 · 东方神话", title: "与凤行",
                 sub: "2024 / 中国大陆 / 仙侠 / 赵丽颖 / 林更新",
                 rating: "7.2", ratingCount: "21.8 万人评价",
                 platforms: "玩偶 | 木偶 | 欧歌", isMain: false)
    ]
}

struct HomeHeroCarousel: View {
    let items: [HeroItem]
    let onTap: (HeroItem) -> Void

    @State private var index: Int? = 0

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                        HeroSlide(item: item, isActive: (index ?? 0) == i) {
                            onTap(item)
                        }
                        .containerRelativeFrame(.horizontal)
                        .id(i)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: Binding<Int?>(get: { index }, set: { index = $0 }))
            .frame(height: 690)

            // 顶部两个圆形按钮（对应正版：左上投屏/分享、右上筛选）
            HStack {
                HeroCircleIcon(systemName: "paperplane") { ToastCenter.shared.show("投屏与分享") }
                Spacer()
                HeroCircleIcon(systemName: "slider.horizontal.3") { ToastCenter.shared.show("首页筛选") }
            }
            .padding(.horizontal, 16)
            .padding(.top, 62)

            // 分页圆点
            HStack(spacing: 6) {
                ForEach(items.indices, id: \.self) { i in
                    Capsule()
                        .fill(i == (index ?? 0) ? Color.white : Color.white.opacity(0.32))
                        .frame(width: i == (index ?? 0) ? 20 : 6, height: 6)
                        .animation(Theme.spring, value: index)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 16)
        }
        .frame(height: 690)
        .clipped()
    }
}

private struct HeroCircleIcon: View {
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background {
                    Circle().fill(.ultraThinMaterial)
                        .overlay(Circle().fill(Color(hex: 0x1E100C, alpha: 0.45)))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 8)
                }
        }
        .pressable(scale: 0.9)
    }
}

private struct HeroSlide: View {
    let item: HeroItem
    let isActive: Bool
    let onTap: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack(alignment: .bottom) {
            RemoteImage(url: item.poster)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(isActive ? 1.0 : 1.06)
                .animation(.easeOut(duration: 1.6), value: isActive)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: Color.black.opacity(0.46), location: 0.0),
                        .init(color: Color.clear, location: 0.17),
                        .init(color: Color.clear, location: 0.45),
                        .init(color: Color(hex: 0x180B08).opacity(0.60), location: 0.67),
                        .init(color: Color(hex: 0x150A07).opacity(0.94), location: 0.86),
                        .init(color: Theme.bg, location: 1.0)
                    ], startPoint: .top, endPoint: .bottom)
                }

            VStack(spacing: 0) {
                // 改编说明
                (Text(item.descPrefix).foregroundColor(.white.opacity(0.86))
                 + Text(item.descAuthor).foregroundColor(Color(hex: 0xFF5F6D)).fontWeight(.bold)
                 + Text(item.descSuffix).foregroundColor(.white.opacity(0.86)))
                    .font(.system(size: 12))
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.6), radius: 4, x: 0, y: 1)

                // 白底胶囊
                Text(item.pill)
                    .font(.system(size: 15, weight: .heavy))
                    .tracking(1.2)
                    .foregroundStyle(Color(hex: 0x1A1010))
                    .padding(.horizontal, 18).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white))
                    .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 8)
                    .padding(.top, 10)

                // 超大剧名
                Text(item.title)
                    .font(.system(size: item.title.count > 5 ? 36 : 44, weight: .black))
                    .tracking(item.title.count > 5 ? 1 : 3)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.65), radius: 12, x: 0, y: 4)
                    .padding(.top, 12)

                // 年份 / 地区 / 类型 / 主演
                Text(item.sub)
                    .font(.system(size: 12.5))
                    .tracking(0.4)
                    .foregroundStyle(.white.opacity(0.86))
                    .padding(.top, 9)

                // 豆瓣评分
                HStack(spacing: 6) {
                    Text("豆")
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: 0x2EBD6B)))
                    Text(item.rating)
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Color(hex: 0xFFD76A))
                    Text("· \(item.ratingCount)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white.opacity(0.78))
                }
                .padding(.top, 10)

                // 多源聚合
                (Text("多源聚合 · ").foregroundColor(.white.opacity(0.55))
                 + Text(item.platforms).foregroundColor(.white.opacity(0.85)).fontWeight(.bold))
                    .font(.system(size: 11.5))
                    .tracking(0.6)
                    .padding(.top, 8)

                // 查看详情并搜源
                Button(action: onTap) {
                    HStack(spacing: 8) {
                        Image(systemName: "play.circle")
                            .font(.system(size: 19, weight: .medium))
                        Text("查看详情并搜源")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(height: 48)
                    .padding(.horizontal, 26)
                    .glass(radius: 24, fill: Color.white.opacity(0.14), stroke: Color.white.opacity(0.28))
                }
                .pressable(scale: 0.95)
                .padding(.top, 14)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 46)
            .offset(y: isActive && appeared ? 0 : 18)
            .opacity(isActive && appeared ? 1 : 0)
            .animation(Theme.spring.delay(0.08), value: appeared)
            .animation(Theme.spring, value: isActive)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .onAppear { appeared = true }
    }
}

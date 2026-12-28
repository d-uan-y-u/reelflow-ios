import SwiftUI
import UIKit

/// 影片详情页（对应预览 `#view-detail`）
/// 结构：顶部背景剧照 + TMDB 剧名 LOGO → 信息 → 播放/待看/收藏/更多 → 简介 → 评分
/// → 上排选源胶囊 → 同源变体卡 → TMDB 匹配条 → 选集（AI 清洗）→ 站点筛选 → 逐集卡片（剧照+剧名+简介）
/// 数据：进入页面即用 TMDB 真实刮削（匹配 → 详情 → LOGO → 逐集 并发），缺图一律用背景图兜底
/// 手势：左边缘右滑返回
struct DetailView: View {
    @EnvironmentObject private var app: AppState

    enum TMDBStatus: Equatable {
        case idle
        case loading
        case matched
        case unmatched
        case failed(String)
    }

    @State private var displayItem: MediaItem = SampleData.yunChuLing
    @State private var logoURL: String?
    @State private var tmdbStatus: TMDBStatus = .idle
    @State private var tmdbName: String?
    @State private var tmdbMatchedCount: Int = 0
    @State private var cachedResult: TMDBService.ScrapeResult?
    @State private var tmdbEps: [Episode] = []

    @State private var sources: [PlaySource] = SampleData.playSources
    @State private var selectedSourceIndex: Int = 1
    @State private var selectedVariantIndex: Int = 0
    @State private var episodes: [Episode] = SampleData.episodes
    @State private var currentEpisode: Int = 0
    @State private var overviewExpanded: Bool = false
    @State private var showRaw: Bool = false
    @State private var showAISheet: Bool = false
    @State private var showPlayer: Bool = false
    @State private var siteFilter: String = "夸克"
    @State private var refreshing: Bool = false

    private var item: MediaItem { displayItem }

    private var selectedSource: PlaySource {
        sources[min(selectedSourceIndex, max(0, sources.count - 1))]
    }
    private var selectedVariant: PlayVariant {
        selectedSource.variants[min(selectedVariantIndex, max(0, selectedSource.variants.count - 1))]
    }
    private var rawFiles: [RawFile] { selectedVariant.files }

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    DetailHero(item: item, logoURL: logoURL)
                    detailContent
                }
            }
            .ignoresSafeArea(edges: .top)

            topBar
        }
        .swipeBack(enabled: !showPlayer && !showAISheet) { app.closeDetail() }
        .onAppear {
            if let d = app.detailItem { start(with: d) } else { start(with: SampleData.yunChuLing) }
        }
        .onChange(of: app.detailItem) { _, newItem in
            if let newItem, newItem.id != displayItem.id { start(with: newItem) }
        }
        .onChange(of: selectedSourceIndex) { _, _ in rebuildEpisodesFromCache() }
        .onChange(of: selectedVariantIndex) { _, _ in rebuildEpisodesFromCache() }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView(episodes: episodes,
                       startIndex: currentEpisode,
                       title: item.title,
                       logoURL: logoURL ?? item.logo,
                       sourceLabel: "\(selectedSource.siteKey) · \(selectedSource.name)")
                .environmentObject(app)
        }
        .sheet(isPresented: $showAISheet) {
            AICleanSheetView(episodes: episodes)
                .environmentObject(app)
                .presentationDetents([.large])
                .presentationCornerRadius(28)
                .presentationBackground(Color(hex: 0x1C0F0B))
        }
    }

    private var detailContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            DetailActionRow(
                onPlay: { openPlayer(0) },
                onWant: { toast("已加入待看") },
                onFav: { toast("已收藏") },
                onMore: { toast("更多操作") }
            )
            overviewBlock
            ratingRow
            SourceSelector(
                sources: sources,
                selectedIndex: $selectedSourceIndex,
                onRefresh: refreshSources
            )
            VariantStrip(
                variants: selectedSource.variants,
                itemTitle: item.title,
                episodeCount: episodes.count,
                poster: item.poster,
                siteKey: selectedSource.siteKey,
                selectedIndex: $selectedVariantIndex
            )
            tmdbBar
            episodeSectionHeader
            siteAndSortRow
            episodeList
        }
        .padding(.horizontal, Theme.Gap.pageH)
        .padding(.bottom, 48)
    }

    // MARK: - 顶栏

    private var topBar: some View {
        HStack {
            GlassCircleButton(systemName: "chevron.left", size: 42) {
                app.closeDetail()
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: - 简介

    private var overviewBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.overview ?? "")
                .font(.system(size: 14))
                .foregroundStyle(Theme.text.opacity(0.88))
                .lineSpacing(4)
                .lineLimit(overviewExpanded ? nil : 3)
                .animation(.easeInOut(duration: 0.25), value: overviewExpanded)
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { overviewExpanded.toggle() }
            } label: {
                Text(overviewExpanded ? "收起简介" : "展开简介")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(Theme.red)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 评分行

    private var ratingRow: some View {
        HStack(spacing: 6) {
            Spacer()
            Text("TMDB")
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: 0x01B4E4)))
            Text(String(format: "%.1f", item.rating ?? 0))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text("· 评分 / 10")
                .font(.system(size: 12))
                .foregroundStyle(Theme.text3)
            Spacer()
        }
        .padding(.vertical, 2)
    }

    // MARK: - TMDB 匹配条

    private var tmdbBar: some View {
        HStack(spacing: 8) {
            tmdbStatusIcon
            tmdbStatusText
                .font(.system(size: 12.5))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button {
                withAnimation(Theme.spring) { showRaw.toggle() }
            } label: {
                Text(showRaw ? "TMDB 简介" : "原文件名")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(showRaw ? .white : Theme.text2)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(showRaw ? Theme.red.opacity(0.85) : Color.white.opacity(0.08)))
                    .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .glass(radius: 16, fill: Color.white.opacity(0.05))
    }

    @ViewBuilder
    private var tmdbStatusIcon: some View {
        switch tmdbStatus {
        case .loading:
            ProgressView()
                .scaleEffect(0.62)
                .frame(width: 20, height: 20)
        case .matched:
            ZStack {
                Circle().fill(Color(hex: 0x39D98A).opacity(0.22)).frame(width: 20, height: 20)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(Color(hex: 0x7FE6B1))
            }
        case .failed, .unmatched:
            ZStack {
                Circle().fill(Color(hex: 0xFF9A6B).opacity(0.22)).frame(width: 20, height: 20)
                Image(systemName: "exclamationmark")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(Color(hex: 0xFF9A6B))
            }
        case .idle:
            Circle().fill(Color.white.opacity(0.15)).frame(width: 20, height: 20)
        }
    }

    @ViewBuilder
    private var tmdbStatusText: some View {
        switch tmdbStatus {
        case .loading:
            Text("正在刮削 TMDB · LOGO / 剧照 / 逐集…").foregroundStyle(Theme.text2)
        case .matched:
            (Text("已匹配 TMDB · ").foregroundColor(Theme.text2)
             + Text("\(tmdbName ?? item.title) (\(String(item.year ?? 2026)))").foregroundColor(Theme.text).fontWeight(.semibold)
             + Text(" · \(episodes.count) 集\(logoURL != nil ? " · 含 LOGO" : "")").foregroundColor(Theme.text2))
        case .unmatched:
            Text("未匹配到 TMDB，点右侧刷新可重新刮削").foregroundColor(Color(hex: 0xFF9A6B))
        case .failed(let msg):
            Text("TMDB 刮削失败：\(msg)").foregroundColor(Color(hex: 0xFF9A6B))
        case .idle:
            Text("等待刮削").foregroundColor(Theme.text3)
        }
    }

    // MARK: - 选集头

    private var episodeSectionHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("选集")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.text)
            Text(showRaw ? "共 \(episodes.count) 集 · 原文件名 · 已识别排序" : "共 \(episodes.count) 集 · 已按集号排序")
                .font(.system(size: 12))
                .foregroundStyle(Theme.text3)
            Spacer()
            Button { showAISheet = true } label: {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                    Text("AI 清洗")
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background {
                    Capsule().fill(Color.white.opacity(0.10))
                        .overlay(Capsule().strokeBorder(Theme.red.opacity(0.55), lineWidth: 1))
                }
            }
            .pressable(scale: 0.93)
        }
    }

    // MARK: - 站点筛选 + 排序

    private var siteAndSortRow: some View {
        HStack(spacing: 8) {
            ForEach(["夸克", "UC", "百度"], id: \.self) { site in
                Button {
                    withAnimation(Theme.fast) { siteFilter = site }
                } label: {
                    TagChip(text: site, selected: siteFilter == site)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "arrow.up.arrow.down")
                Text("集号升序 · 01→\(String(format: "%02d", episodes.count))")
            }
            .font(.system(size: 11))
            .foregroundStyle(Theme.text3)
        }
    }

    // MARK: - 逐集卡片列表

    private var episodeList: some View {
        LazyVStack(spacing: 10) {
            ForEach(Array(episodes.enumerated()), id: \.element.id) { idx, ep in
                EpisodeCardView(episode: ep,
                                isCurrent: idx == currentEpisode,
                                showRaw: showRaw) {
                    openPlayer(idx)
                }
            }
        }
    }

    // MARK: - 数据加载（真实 TMDB 刮削）

    private func start(with base: MediaItem) {
        displayItem = base
        logoURL = base.logo
        tmdbStatus = .idle
        tmdbName = nil
        tmdbMatchedCount = 0
        sources = SampleData.playSources
        selectedSourceIndex = 1
        selectedVariantIndex = 0
        overviewExpanded = false
        currentEpisode = 0
        cachedResult = nil
        tmdbEps = []
        if base.id == "yunchuling" {
            episodes = SampleData.episodes
        } else {
            let count = base.episodeCount ?? 12
            episodes = (1...max(1, count)).map { n in
                Episode(number: n, title: "第\(n)集", overview: "", still: base.backdrop ?? base.poster,
                        runtime: nil, airDate: nil, rawName: nil, playURL: nil)
            }
        }
        if let cached = app.cachedScrape(for: base) {
            apply(cached, base: base)
            return
        }
        Task { await scrape(base, force: false) }
    }

    private func scrape(_ base: MediaItem, force: Bool) async {
        let key = app.settings.tmdbAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            tmdbStatus = .unmatched
            return
        }
        if !force { tmdbStatus = .loading }
        // 给 TMDB 匹配用的原始文件名：云初令用演示的 24 条乱文件名（真接猫源后可替换为真实返回）
        let raw = base.id == "yunchuling" ? rawFiles : []
        do {
            let result = try await app.tmdb.scrape(query: base.title,
                                                   year: base.year,
                                                   rawFiles: raw,
                                                   fallbackBackdrop: base.backdrop,
                                                   forcedImage: base.poster,
                                                   season: base.tmdbSeason ?? 1)
            app.storeScrape(result, for: base)
            apply(result, base: base)
        } catch {
            let msg = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            let still = base.backdrop ?? base.poster
            episodes = episodes.map { ep in
                var e = ep
                if e.still == nil || e.still?.isEmpty == true { e.still = still }
                return e
            }
            if let te = error as? TMDBService.TMDBError, case .noMatch = te {
                tmdbStatus = .unmatched
            } else {
                tmdbStatus = .failed(msg)
            }
        }
    }

    private func apply(_ result: TMDBService.ScrapeResult, base: MediaItem) {
        cachedResult = result
        tmdbEps = result.rawEpisodes
        tmdbStatus = .matched
        tmdbName = result.detail.name
        tmdbMatchedCount = result.tmdbCount
        logoURL = result.logo ?? base.logo

        var mergedItem = base
        if let ov = result.detail.overview, !ov.isEmpty { mergedItem.overview = ov }
        if let vote = result.detail.vote_average, vote > 0 { mergedItem.rating = vote }
        mergedItem.backdrop = result.backdrop ?? base.backdrop
        mergedItem.backdropFallback = result.backdrop ?? base.backdrop ?? base.poster
        if let p = TMDBService.imageURL(result.detail.poster_path, size: "w780") { mergedItem.poster = p }
        mergedItem.logo = logoURL
        mergedItem.tmdbID = result.tvID
        if let year = result.detail.year { mergedItem.year = year }
        let genres = (result.detail.genres ?? []).map { $0.name }
        if !genres.isEmpty { mergedItem.genres = genres }
        displayItem = mergedItem
        rebuildEpisodes()
        // 预取图片：LOGO / 背景 / 剧照全部提前进内存缓存，翻页零等待
        var urls: [String] = episodes.compactMap { $0.still }
        if let l = logoURL { urls.append(l) }
        if let p = mergedItem.poster { urls.append(p) }
        if let b = mergedItem.backdrop { urls.append(b) }
        ImageCache.shared.prefetch(urls)
    }

    /// 切换选源/变体时：用已缓存的 TMDB 逐集 + 新源的原始文件名本地合并（不重复打 TMDB，瞬间完成）
    private func rebuildEpisodesFromCache() {
        guard cachedResult != nil else { return }
        rebuildEpisodes()
    }

    private func rebuildEpisodes() {
        let fallbackStill = item.backdropFallback ?? item.backdrop ?? item.poster
        let raw: [RawFile]
        if item.id == "yunchuling" {
            raw = rawFiles
        } else if !tmdbEps.isEmpty {
            raw = tmdbEps.map { RawFile(name: String(format: "第%02d集", $0.number), url: "", size: nil) }
        } else {
            raw = TMDBService.syntheticRawFiles(count: item.episodeCount ?? 12)
        }
        episodes = TMDBService.merge(rawFiles: raw,
                                     tmdbEpisodes: tmdbEps,
                                     season: item.tmdbSeason ?? 1,
                                     fallbackStill: fallbackStill,
                                     fallbackOverview: item.overview)
        if currentEpisode >= episodes.count { currentEpisode = 0 }
        let stills = episodes.compactMap { $0.still }
        if !stills.isEmpty { ImageCache.shared.prefetch(stills) }
    }

    // MARK: - 动作

    private func openPlayer(_ index: Int) {
        currentEpisode = index
        showPlayer = true
    }

    private func refreshSources() {
        guard !refreshing else { return }
        refreshing = true
        app.clearScrapeCache()
        Task {
            await scrape(item, force: true)
            refreshing = false
            toast("已重新刮削 TMDB · \(episodes.count) 集\(logoURL != nil ? " · 含 LOGO" : "")")
        }
    }

    private func toast(_ msg: String) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        ToastCenter.shared.show(msg)
    }
}

// MARK: - 顶部背景（横版剧照 + 渐隐 + TMDB 剧名 LOGO）

private struct DetailHero: View {
    let item: MediaItem
    let logoURL: String?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: item.backdrop ?? item.poster)
                .frame(height: 300)
                .frame(maxWidth: .infinity)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: Color.black.opacity(0.25), location: 0),
                        .init(color: Color.clear, location: 0.3),
                        .init(color: Theme.bg.opacity(0.75), location: 0.78),
                        .init(color: Theme.bg, location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .overlay(alignment: .top) {
                    LinearGradient(colors: [Color.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 130)
                }
            VStack(alignment: .leading, spacing: 8) {
                if let logoURL, !logoURL.isEmpty {
                    LogoImage(url: logoURL)
                        .frame(height: 58)
                        .frame(maxWidth: 260, alignment: .leading)
                        .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 4)
                        .transition(.opacity)
                } else {
                    Text(item.title)
                        .font(.system(size: 34, weight: .heavy))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 4)
                }
                Text(item.subtitle ?? "")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.text2)
                HStack(spacing: 6) {
                    ForEach(item.genres, id: \.self) { g in
                        Text(g)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.text2)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.09)))
                    }
                }
            }
            .padding(.horizontal, Theme.Gap.pageH)
            .padding(.bottom, 16)
            .animation(.easeOut(duration: 0.3), value: logoURL)
        }
        .frame(height: 300)
    }
}

// MARK: - 播放 / 待看 / 收藏 / 更多

private struct DetailActionRow: View {
    let onPlay: () -> Void
    let onWant: () -> Void
    let onFav: () -> Void
    let onMore: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onPlay) {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    Text("播放").font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .glass(radius: 25, fill: Color.white.opacity(0.16))
            }
            .pressable(scale: 0.95)

            Button(action: onWant) {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                    Text("待看").font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(width: 108, height: 50)
                .glass(radius: 25, fill: Color.white.opacity(0.09))
            }
            .pressable(scale: 0.95)

            GlassCircleButton(systemName: "heart", size: 50, action: onFav)
            GlassCircleButton(systemName: "ellipsis", size: 50, action: onMore)
        }
    }
}

// MARK: - 上排：播放资源（选源胶囊）

private struct SourceSelector: View {
    let sources: [PlaySource]
    @Binding var selectedIndex: Int
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("播放资源")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.red)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.06)))
                }
                .buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(sources.enumerated()), id: \.element.id) { idx, src in
                        SourcePill(name: src.name, count: src.variants.count, selected: idx == selectedIndex) {
                            withAnimation(Theme.spring) { selectedIndex = idx }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollClipDisabled()
        }
    }
}

private struct SourcePill: View {
    let name: String
    let count: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(name).font(.system(size: 13.5, weight: selected ? .semibold : .medium))
                Text("· \(count)").font(.system(size: 12.5, weight: .medium)).opacity(0.8)
            }
            .foregroundStyle(selected ? .white : Theme.text2)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background {
                Capsule(style: .continuous)
                    .fill(selected
                          ? AnyShapeStyle(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                          : AnyShapeStyle(Color.white.opacity(0.07)))
                    .overlay {
                        Capsule().strokeBorder(selected ? Color.white.opacity(0.20) : Theme.line, lineWidth: 1)
                    }
                    .shadow(color: selected ? Theme.red.opacity(0.35) : .clear, radius: 12, x: 0, y: 6)
            }
        }
        .pressable(scale: 0.94)
    }
}

// MARK: - 同源变体卡（横滑）

private struct VariantStrip: View {
    let variants: [PlayVariant]
    let itemTitle: String
    let episodeCount: Int
    let poster: String?
    let siteKey: String
    @Binding var selectedIndex: Int

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(variants.enumerated()), id: \.element.id) { idx, v in
                    let sel = idx == selectedIndex
                    Button {
                        withAnimation(Theme.spring) { selectedIndex = idx }
                    } label: {
                        HStack(spacing: 10) {
                            RemoteImage(url: poster)
                                .frame(width: 54, height: 78)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(itemTitle).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Theme.text)
                                Text(idx == 0 ? "全\(episodeCount)集" : (v.quality ?? v.label))
                                    .font(.system(size: 12)).foregroundStyle(Theme.text2)
                                HStack(spacing: 4) {
                                    Image(systemName: "externaldrive.fill.badge.icloud")
                                        .font(.system(size: 10))
                                    Text("「盘」\(siteKey)").font(.system(size: 11))
                                    Spacer(minLength: 0)
                                    if sel {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 15))
                                            .foregroundStyle(Color.white.opacity(0.9))
                                    }
                                }
                                .foregroundStyle(sel ? Theme.text2 : Theme.text3)
                            }
                            .frame(width: 118, alignment: .leading)
                        }
                        .padding(8)
                        .background {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(sel ? Color.white.opacity(0.10) : Color.white.opacity(0.05))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(sel ? Theme.red : Theme.line, lineWidth: sel ? 1.4 : 1)
                                }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
    }
}

// MARK: - Toast

@MainActor
final class ToastCenter: ObservableObject {
    static let shared = ToastCenter()
    @Published var message: String?
    private var work: DispatchWorkItem?

    func show(_ msg: String) {
        work?.cancel()
        withAnimation(Theme.spring) { message = msg }
        let w = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.25)) { self?.message = nil }
        }
        work = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: w)
    }
}

struct ToastHost: View {
    @ObservedObject private var center = ToastCenter.shared
    var body: some View {
        if let m = center.message {
            Text(m)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 18).padding(.vertical, 11)
                .glass(radius: 22, fill: Color.black.opacity(0.45))
                .transition(.move(edge: .top).combined(with: .opacity))
                .padding(.top, 60)
                .frame(maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)
        }
    }
}

// MARK: - AI 清洗抽屉

struct AICleanSheetView: View {
    @Environment(\.dismiss) private var dismiss
    let episodes: [Episode]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("AI 清洗").font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.text)
                    Text("纯规则识别乱标题并升序排序 · 可选用 AI 兜底")
                        .font(.system(size: 12)).foregroundStyle(Theme.text3)
                }
                Spacer()
                GlassCircleButton(systemName: "xmark", size: 36) { dismiss() }
            }
            .padding(.top, 18)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(episodes) { ep in
                        parseRow(ep)
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(Theme.text)
    }

    private func parseRow(_ ep: Episode) -> some View {
        let parsed = EpisodeTitleParser.parse(ep.rawName ?? "")
        return VStack(alignment: .leading, spacing: 5) {
            Text(ep.rawName ?? "")
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Color(hex: 0xFFC470))
                .lineLimit(2)
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 11)).foregroundStyle(Color(hex: 0x7FE6B1))
                Text(String(format: "第%02d集", ep.number))
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(Color(hex: 0x7FE6B1))
                Text("· \(ep.title)").font(.system(size: 12)).foregroundStyle(Theme.text2).lineLimit(1)
                Spacer()
                Text(parsed.episode == ep.number ? "规则命中" : "按顺序补齐")
                    .font(.system(size: 10.5)).foregroundStyle(Theme.text3)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
    }
}
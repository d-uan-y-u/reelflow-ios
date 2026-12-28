import SwiftUI

/// 发现页（对应预览 `#page-discover`）
struct DiscoverView: View {
    @EnvironmentObject private var app: AppState

    @State private var site: String = "全部站点"
    @State private var category: String = "剧集"
    @State private var filter: String = "综合排序"
    @State private var loadingMore = false
    @State private var loadedMore = false

    private let sites = ["全部站点", "「盘」玩偶", "「盘」木偶", "「盘」多多", "「盘」欧歌", "「盘」光年"]
    private let categories = ["电影", "剧集", "综艺", "动漫", "短剧", "纪录片", "4K 专区", "直播"]
    private let filters = ["综合排序", "最新", "最热", "高分", "全部地区", "全部年份"]

    private let gridItems: [MediaItem] = [
        SampleData.yunChuLing, SampleData.fanhua, SampleData.qyn2, SampleData.yufengxing,
        SampleData.yunChuLing, SampleData.fanhua, SampleData.qyn2, SampleData.yufengxing,
        SampleData.yunChuLing, SampleData.fanhua, SampleData.qyn2, SampleData.yufengxing
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                sitePills
                categoryGrid
                filterChips
                posterGrid
                loadMoreButton
            }
            .padding(.top, 64)
            .padding(.bottom, 122)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("发现").font(.system(size: 34, weight: .heavy)).foregroundStyle(Theme.text)
            Text("\(site) · 分类「\(category)」· 共 2,418 部")
                .font(.system(size: 13)).foregroundStyle(Theme.text3)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private var sitePills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(sites, id: \.self) { s in
                    Button {
                        withAnimation(Theme.spring) { site = s }
                    } label: {
                        TagChip(text: s, selected: site == s)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.Gap.pageH)
            .padding(.vertical, 2)
        }
    }

    private var categoryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(categories, id: \.self) { c in
                Button {
                    withAnimation(Theme.spring) { category = c }
                } label: {
                    Text(c)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(category == c ? .white : Theme.text2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(category == c
                                      ? AnyShapeStyle(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                                      : AnyShapeStyle(Color.white.opacity(0.07)))
                                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(category == c ? Color.white.opacity(0.2) : Theme.line, lineWidth: 1))
                        }
                }
                .pressable(scale: 0.95)
            }
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filters, id: \.self) { f in
                    Button {
                        withAnimation(Theme.spring) { filter = f }
                    } label: {
                        Text(f)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(filter == f ? .white : Theme.text2)
                            .padding(.horizontal, 13).padding(.vertical, 7)
                            .background {
                                Capsule().fill(filter == f ? AnyShapeStyle(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Color.white.opacity(0.06)))
                                    .overlay(Capsule().strokeBorder(filter == f ? Color.white.opacity(0.18) : Theme.line, lineWidth: 1))
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.Gap.pageH)
        }
    }

    private var posterGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 10) {
            ForEach(Array(gridItems.enumerated()), id: \.offset) { _, item in
                Button {
                    if item.id == SampleData.yunChuLing.id { app.openDetail(item) }
                    else { ToastCenter.shared.show("「\(item.title)」· 预览仅演示《云初令》链路") }
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        RemoteImage(url: item.poster)
                            .aspectRatio(3 / 4.2, contentMode: .fill)
                        LinearGradient(colors: [.clear, Color.black.opacity(0.82)], startPoint: .center, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 2) {
                            Spacer()
                            Text(item.title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                            Text(String(format: "%.1f", item.rating ?? 0)).font(.system(size: 10.5, weight: .bold)).foregroundStyle(Color(hex: 0xFFC470))
                        }
                        .padding(8)
                        VStack {
                            HStack {
                                Text(category == "4K 专区" ? "4K" : (category == "电影" ? "电影" : "剧集"))
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 6).padding(.vertical, 2.5)
                                    .background(Capsule().fill(Color.black.opacity(0.55)))
                                Spacer()
                            }
                            Spacer()
                        }
                        .padding(6)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private var loadMoreButton: some View {
        Button {
            guard !loadingMore, !loadedMore else { return }
            loadingMore = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                loadingMore = false
                loadedMore = true
                ToastCenter.shared.show("已加载 18 / 24 条")
            }
        } label: {
            Text(loadingMore ? "正在加载第 2 页…" : (loadedMore ? "已到底 · 第 2 / 3 页" : "加载更多（第 2 / 3 页）"))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.text2)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .glass(radius: 16, fill: Color.white.opacity(0.06))
        }
        .pressable(scale: 0.97)
        .disabled(loadingMore)
        .padding(.horizontal, Theme.Gap.pageH)
        .padding(.top, 4)
    }
}
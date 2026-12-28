import SwiftUI

/// 搜索页（对应预览 `#page-search`）：先做与预览一致的 UI 骨架 + 本地样例结果；接猫源后走多站点并发搜索
struct SearchView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var query: String = "云初令"
    @State private var siteTab: String = "全部 23"
    @State private var progress: Double = 0
    @FocusState private var focused: Bool

    private let siteTabs: [(String, Bool)] = [("全部 23", false), ("玩偶 12", false), ("木偶 8", false), ("多多 0 · 超时", true), ("欧歌 3", false), ("光年 0 · 失败", true)]

    private struct Result: Identifiable {
        let id = UUID()
        let title: String
        let meta: String
        let tags: [String]
        let poster: String
        let isMain: Bool
    }

    private let results: [Result] = [
        Result(title: "云初令", meta: "2026 · 中国大陆 · 古装 · 全 24 集", tags: ["玩偶", "木偶", "欧歌", "豆瓣 6.3"], poster: SampleData.poster, isMain: true),
        Result(title: "云初令 · 杀青特辑", meta: "2026 · 花絮 · 12 分钟 · 1080P", tags: ["玩偶", "木偶"], poster: SampleData.stills[2], isMain: false),
        Result(title: "云初令 · 游园惊梦预告", meta: "2026 · 预告片 · 02:18 · 4K", tags: ["欧歌", "玩偶"], poster: SampleData.stills[1], isMain: false)
    ]

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(spacing: 12) {
                searchBar
                progressRow
                siteTabsRow
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 10) {
                        ForEach(results) { r in
                            resultRow(r)
                        }
                        Text("已显示全部结果 · 共 23 条")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.text3)
                            .padding(.top, 10)
                    }
                    .padding(.horizontal, Theme.Gap.pageH)
                    .padding(.bottom, 40)
                }
            }
            .padding(.top, 12)
        }
        .swipeBack { dismiss() }
        .onAppear { focused = false }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text2)
                TextField("搜片名、演员、关键词", text: $query)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.text)
                    .focused($focused)
                    .submitLabel(.search)
                    .onSubmit { runSearch() }
                if !query.isEmpty {
                    Button {
                        query = ""
                        focused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.text3)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .glass(radius: 24, fill: Color.white.opacity(0.08))

            Button("取消") { dismiss() }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.text2)
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private var progressRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(query.isEmpty ? "输入片名开始搜索" : "同时搜索 5 个站点")
                    .font(.system(size: 12)).foregroundStyle(Theme.text3)
                Spacer()
                Text(query.isEmpty ? "" : "23 条结果").font(.system(size: 12)).foregroundStyle(Color(hex: 0x7FE6B1))
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.10)).frame(height: 3)
                    Capsule().fill(Theme.red).frame(width: g.size.width * (query.isEmpty ? 0 : 0.86), height: 3)
                }
            }
            .frame(height: 3)
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private var siteTabsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(siteTabs.indices, id: \.self) { i in
                    let tab = siteTabs[i]
                    Button {
                        withAnimation(Theme.spring) { siteTab = tab.0 }
                        if tab.1 { ToastCenter.shared.show("该站点请求超时 · 已保留其他站点结果") }
                    } label: {
                        Text(tab.0)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(tab.1 ? Color(hex: 0xFF9A6B) : (siteTab == tab.0 ? .white : Theme.text2))
                            .padding(.horizontal, 13).padding(.vertical, 7)
                            .background {
                                Capsule()
                                    .fill(siteTab == tab.0 ? AnyShapeStyle(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Color.white.opacity(0.06)))
                                    .overlay(Capsule().strokeBorder(siteTab == tab.0 ? Color.white.opacity(0.18) : Theme.line, lineWidth: 1))
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.Gap.pageH)
        }
    }

    private func resultRow(_ r: Result) -> some View {
        Button {
            if r.isMain { dismiss(); app.openDetail(SampleData.yunChuLing) }
            else { ToastCenter.shared.show("「\(r.title)」· 预览仅演示《云初令》链路") }
        } label: {
            HStack(spacing: 12) {
                RemoteImage(url: r.poster)
                    .frame(width: 62, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 6) {
                    Text(r.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    Text(r.meta).font(.system(size: 12)).foregroundStyle(Theme.text3).lineLimit(1)
                    HStack(spacing: 5) {
                        ForEach(r.tags, id: \.self) { t in
                            Text(t)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(t.contains("豆瓣") ? Color(hex: 0x7FD6FF) : Theme.text2)
                                .padding(.horizontal, 6).padding(.vertical, 2.5)
                                .background(RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.08)))
                        }
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.text3)
            }
            .padding(10)
            .glass(radius: 18, fill: Color.white.opacity(0.055))
        }
        .buttonStyle(.plain)
    }

    private func runSearch() {
        focused = false
        progress = 0
        withAnimation(.easeInOut(duration: 0.6)) { progress = 0.86 }
    }
}
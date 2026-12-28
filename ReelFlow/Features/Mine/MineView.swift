import SwiftUI

/// 我的页（对应预览 `#page-mine`）
struct MineView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                profile
                statsRow
                continueWatching
                wantList
                favorites
                history
            }
            .padding(.top, 64)
            .padding(.bottom, 122)
        }
    }

    private var profile: some View {
        HStack(spacing: 12) {
            Text("清")
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(Circle().fill(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
            VStack(alignment: .leading, spacing: 4) {
                Text("清禾").font(.system(size: 22, weight: .heavy)).foregroundStyle(Theme.text)
                Text("本机播放 · 无需账号 · 数据仅保存在本机").font(.system(size: 12)).foregroundStyle(Theme.text3)
            }
            Spacer()
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            statCard("12", "继续观看")
            statCard("4", "待看")
            statCard("18", "收藏")
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private func statCard(_ value: String, _ label: String) -> some View {
        VStack(spacing: 5) {
            Text(value).font(.system(size: 20, weight: .heavy)).foregroundStyle(Theme.text)
            Text(label).font(.system(size: 11.5)).foregroundStyle(Theme.text3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .glass(radius: 16, fill: Color.white.opacity(0.06))
    }

    private var continueWatching: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "继续观看", more: "全部") {}
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    mineContinue("云初令 · 第03集 入府", 0.28, "45:10", SampleData.stills[0], openDetail: true)
                    mineContinue("繁花 · 第01集", 0.62, "47:20", SampleData.posterFanhua, openDetail: false)
                }
                .padding(.horizontal, Theme.Gap.pageH)
            }
        }
    }

    private func mineContinue(_ title: String, _ progress: Double, _ time: String, _ image: String, openDetail: Bool) -> some View {
        Button {
            if openDetail { app.openDetail(SampleData.yunChuLing) }
            else { ToastCenter.shared.show("预览仅演示《云初令》链路") }
        } label: {
            ZStack(alignment: .bottomLeading) {
                RemoteImage(url: image)
                LinearGradient(colors: [.clear, Color.black.opacity(0.82)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    Spacer()
                    Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    Text("已看 \(Int(progress * 100))% · \(time)").font(.system(size: 10.5)).foregroundStyle(Theme.text2)
                }
                .padding(10)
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

    private var wantList: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "待看 · 4", more: "管理") {}
            VStack(spacing: 8) {
                wantRow("云初令", "2026 · 古装 · 24 集 · 已更完", SampleData.poster, main: true)
                wantRow("庆余年 第二季", "2024 · 古装 · 36 集", SampleData.posterQYN, main: false)
                wantRow("与凤行", "2024 · 仙侠 · 39 集", SampleData.posterYFX, main: false)
            }
            .padding(.horizontal, Theme.Gap.pageH)
        }
    }

    private func wantRow(_ title: String, _ sub: String, _ poster: String, main: Bool) -> some View {
        Button {
            if main { app.openDetail(SampleData.yunChuLing) }
            else { ToastCenter.shared.show("「\(title)」· 预览仅演示《云初令》链路") }
        } label: {
            HStack(spacing: 12) {
                RemoteImage(url: poster)
                    .frame(width: 46, height: 62)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                    Text(sub).font(.system(size: 12)).foregroundStyle(Theme.text3)
                }
                Spacer()
                Text("查看")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Capsule().fill(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)))
            }
            .padding(10)
            .glass(radius: 16, fill: Color.white.opacity(0.055))
        }
        .buttonStyle(.plain)
    }

    private var favorites: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "收藏 · 18", more: "全部") {}
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach([SampleData.yunChuLing, SampleData.fanhua, SampleData.qyn2, SampleData.yufengxing]) { item in
                        Button {
                            if item.id == SampleData.yunChuLing.id { app.openDetail(item) }
                            else { ToastCenter.shared.show("「\(item.title)」· 预览仅演示《云初令》链路") }
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                RemoteImage(url: item.poster).frame(width: 86, height: 122)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text(item.title).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
                            }
                            .frame(width: 86, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.Gap.pageH)
            }
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "观看历史", more: "清空") { ToastCenter.shared.show("清空历史") }
            VStack(spacing: 8) {
                Button {
                    app.openDetail(SampleData.yunChuLing)
                } label: {
                    HStack(spacing: 12) {
                        RemoteImage(url: SampleData.stills[1]).frame(width: 62, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("云初令 · 第03集 入府").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.text)
                            Text("昨天 23:14 · 看到 12:36").font(.system(size: 11.5)).foregroundStyle(Theme.text3)
                        }
                        Spacer()
                        Text("续播").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.red)
                    }
                    .padding(10)
                    .glass(radius: 16, fill: Color.white.opacity(0.05))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Theme.Gap.pageH)
        }
    }
}
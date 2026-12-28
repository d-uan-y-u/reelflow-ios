import SwiftUI

/// 设置页（对应预览 `#page-settings`）
struct SettingsView: View {
    @EnvironmentObject private var app: AppState
    @State private var showSources = false

    var body: some View {
        ZStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    quickCards
                    settingsGroup("内容与服务") {
                        row("站源管理", systemName: "tray.full.fill", tint: Theme.red, trailing: "\(app.sites.count) 个源 · 34 站点") { showSources = true }
                        row("影视信息（TMDB）", systemName: "tv.fill", tint: Color(hex: 0x46A0FF), trailing: app.settings.tmdbAPIKey.isEmpty ? "未配置" : "已配置") { ToastCenter.shared.show("TMDB 设置 · 在设置里填写 API Key") }
                        row("播放与续播", systemName: "play.circle.fill", tint: Color(hex: 0x39D98A), trailing: "\(app.settings.defaultPlayer) · 记忆进度") { ToastCenter.shared.show("播放与续播") }
                        row("弹幕与匹配", systemName: "message.fill", tint: Color(hex: 0xFFAA3C), trailing: "2 个弹幕源") { ToastCenter.shared.show("弹幕与匹配") }
                    }
                    settingsGroup("应用偏好") {
                        row("订阅配置中心", systemName: "bookmark.fill", tint: Color(hex: 0x9678FF), trailing: "3 个订阅") { ToastCenter.shared.show("订阅配置中心") }
                        row("数据与网络", systemName: "globe.asia.australia.fill", tint: Color(hex: 0x46A0FF), trailing: "缓存 128 MB") { ToastCenter.shared.show("数据与网络") }
                        row("运行与诊断", systemName: "waveform.path.ecg", tint: Color(hex: 0x39D98A), trailing: "JavaScriptCore · 正常") { ToastCenter.shared.show("运行与诊断") }
                    }
                    settingsGroup("关于 ReelFlow") {
                        row("版本更新", systemName: "arrow.up.circle.fill", tint: Color(hex: 0xEE3D50), trailing: "NEW · 5.2.5+261225") { ToastCenter.shared.show("检查更新") }
                        row("功能引导", systemName: "lightbulb.fill", tint: Color(hex: 0xFFAA3C), trailing: "重播 6 段动画") { ToastCenter.shared.show("功能引导") }
                        row("公告", systemName: "megaphone.fill", tint: Color(hex: 0x9678FF), trailing: "") { ToastCenter.shared.show("公告") }
                        row("交流与支持", systemName: "paperplane.fill", tint: Color(hex: 0x46A0FF), trailing: "TG @reelflow2") { ToastCenter.shared.show("交流与支持") }
                    }
                }
                .padding(.top, 64)
                .padding(.bottom, 122)
            }

            if showSources {
                SourcesView(onBack: { withAnimation(Theme.easeIOS) { showSources = false } })
                    .transition(.move(edge: .trailing))
                    .zIndex(10)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("设置").font(.system(size: 34, weight: .heavy)).foregroundStyle(Theme.text)
            Text("ReelFlow 5.2.0 (261113) · 暗色外观").font(.system(size: 13)).foregroundStyle(Theme.text3)
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private var quickCards: some View {
        HStack(spacing: 10) {
            quickCard("play.fill", Theme.red, "播放", "\(app.settings.defaultPlayer) · 自动连播")
            quickCard("circle.lefthalf.filled", Color(hex: 0xFF5A6E), "外观", "暗色 · 跟随系统")
            quickCard("message.fill", Color(hex: 0xFF7A8A), "弹幕", "已启用 · 自动匹配")
        }
        .padding(.horizontal, Theme.Gap.pageH)
    }

    private func quickCard(_ icon: String, _ tint: Color, _ title: String, _ sub: String) -> some View {
        Button {
            ToastCenter.shared.show(title)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 9).fill(tint.opacity(0.18)))
                Text(title).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Theme.text)
                Text(sub).font(.system(size: 10.5)).foregroundStyle(Theme.text3).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .glass(radius: 18, fill: Color.white.opacity(0.06))
        }
        .pressable(scale: 0.96)
    }

    @ViewBuilder
    private func settingsGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Theme.text3)
                .padding(.horizontal, Theme.Gap.pageH + 6)
            VStack(spacing: 0) { content() }
                .glass(radius: 20, fill: Color.white.opacity(0.055))
                .padding(.horizontal, Theme.Gap.pageH)
        }
    }

    private func row(_ title: String, systemName: String, tint: Color, trailing: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 30, height: 30)
                    .background(RoundedRectangle(cornerRadius: 9).fill(tint.opacity(0.16)))
                Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text)
                Spacer()
                if trailing.hasPrefix("NEW") {
                    Text("NEW")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Theme.red))
                    Text(trailing.replacingOccurrences(of: "NEW · ", with: ""))
                        .font(.system(size: 12)).foregroundStyle(Theme.text3)
                } else if !trailing.isEmpty {
                    Text(trailing).font(.system(size: 12)).foregroundStyle(Theme.text3)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.text3)
            }
            .padding(.horizontal, 14)
            .frame(height: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
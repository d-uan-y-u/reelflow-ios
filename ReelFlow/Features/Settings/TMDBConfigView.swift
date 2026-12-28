import SwiftUI

/// TMDB 配置页：API Key / API 地址 / 代理，支持一键测试连接（返回耗时与命中片名）
struct TMDBConfigView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var key: String = ""
    @State private var base: String = ""
    @State private var proxy: String = ""
    @State private var testing: Bool = false
    @State private var testMessage: String?
    @State private var testOK: Bool = false
    @State private var loaded: Bool = false

    var body: some View {
        ZStack {
            Color(hex: 0x160C09).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    field(title: "API Key",
                          hint: "v3 API Key（32 位）或 v4 Read Token（eyJ 开头）",
                          text: $key)
                    field(title: "API 地址",
                          hint: "默认 https://api.tmdb.org/3，备选 https://api.themoviedb.org/3",
                          text: $base)
                    field(title: "代理前缀（可选）",
                          hint: "填了则优先走代理，例如 https://你的代理/3",
                          text: $proxy)

                    testButton
                    if let testMessage {
                        resultBox(testMessage)
                    }
                    saveButton
                    Text("提示：片名 LOGO、逐集剧照与简介都在打开详情页时并发刮削；TMDB 缺图会自动用整剧背景图兜底，不会出现空白占位。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.text3)
                        .lineSpacing(3)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 36)
            }
        }
        .onAppear {
            guard !loaded else { return }
            key = app.settings.tmdbAPIKey
            base = app.settings.tmdbBaseURL
            proxy = app.settings.tmdbProxy
            loaded = true
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("影视信息（TMDB）").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.text)
                Text("真实刮削：片名 LOGO · 逐集剧照 · 剧名 · 简介").font(.system(size: 12)).foregroundStyle(Theme.text3)
            }
            Spacer()
            GlassCircleButton(systemName: "xmark", size: 36) { dismiss() }
        }
        .padding(.top, 18)
    }

    private func field(title: String, hint: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.text2)
            TextField("", text: text, prompt: Text(hint).foregroundColor(Theme.text3))
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(.white)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.07)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line, lineWidth: 1))
            Text(hint).font(.system(size: 10.5)).foregroundStyle(Theme.text3)
        }
    }

    private var testButton: some View {
        Button { test() } label: {
            HStack(spacing: 8) {
                if testing {
                    ProgressView().scaleEffect(0.7).tint(.white)
                } else {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                }
                Text(testing ? "正在测试连接…" : "测试连接（搜索「云初令」）")
                    .font(.system(size: 14.5, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .glass(radius: 24, fill: Color.white.opacity(0.10))
        }
        .pressable(scale: 0.96)
        .disabled(testing)
        .padding(.top, 4)
    }

    private func resultBox(_ msg: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: testOK ? "checkmark.circle.fill" : "xmark.octagon.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(testOK ? Color(hex: 0x7FE6B1) : Color(hex: 0xFF9A6B))
            Text(msg)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(testOK ? Color(hex: 0x39D98A).opacity(0.5) : Color(hex: 0xFF9A6B).opacity(0.5), lineWidth: 1))
    }

    private var saveButton: some View {
        Button { save() } label: {
            Text("保存设置")
                .font(.system(size: 15.5, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Capsule().fill(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)))
        }
        .pressable(scale: 0.96)
    }

    private func effectiveBase() -> String {
        let p = proxy.trimmingCharacters(in: .whitespaces)
        if !p.isEmpty { return p }
        let b = base.trimmingCharacters(in: .whitespaces)
        return b.isEmpty ? AppSettings.defaultTMDBBase : b
    }

    private func test() {
        guard !testing else { return }
        testing = true
        testMessage = nil
        let svc = TMDBService()
        svc.config = .init(baseURL: effectiveBase(), apiKey: key.trimmingCharacters(in: .whitespacesAndNewlines))
        Task {
            let t0 = Date()
            do {
                let results = try await svc.searchTV(query: "云初令")
                let ms = Int(Date().timeIntervalSince(t0) * 1000)
                let hit = results.first?.name ?? "无结果"
                testOK = true
                testMessage = "连接成功 · \(ms) ms · 返回 \(results.count) 条 · 首个：\(hit)"
            } catch {
                testOK = false
                testMessage = "失败：\(error.localizedDescription)"
            }
            testing = false
        }
    }

    private func save() {
        app.settings.tmdbAPIKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = base.trimmingCharacters(in: .whitespaces)
        app.settings.tmdbBaseURL = b.isEmpty ? AppSettings.defaultTMDBBase : b
        app.settings.tmdbProxy = proxy.trimmingCharacters(in: .whitespaces)
        app.clearScrapeCache()
        ToastCenter.shared.show("TMDB 设置已保存")
        dismiss()
    }
}

/// 播放与缓存偏好：缓存时长（立即生效）、自动连播、流畅拖动
struct PlayerPrefsView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    private let cacheOptions: [(title: String, value: Int, note: String)] = [
        ("5 分钟", 5, "省流量"),
        ("15 分钟", 15, "推荐 · 日常追剧"),
        ("30 分钟", 30, "较长缓冲"),
        ("60 分钟", 60, "电影够用"),
        ("整集（自动）", 0, "交给系统缓冲到整集")
    ]

    var body: some View {
        ZStack {
            Color(hex: 0x160C09).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("播放与缓存").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.text)
                            Text("缓存时长 / 流畅拖动 / 自动连播").font(.system(size: 12)).foregroundStyle(Theme.text3)
                        }
                        Spacer()
                        GlassCircleButton(systemName: "xmark", size: 36) { dismiss() }
                    }
                    .padding(.top, 18)

                    Text("缓存时长（播放中立即生效）")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Theme.text2)
                        .padding(.top, 4)

                    VStack(spacing: 8) {
                        ForEach(cacheOptions, id: \.value) { opt in
                            Button {
                                app.settings.cacheMinutes = opt.value
                                ToastCenter.shared.show("缓存时长：\(opt.title)")
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(opt.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                                        Text(opt.note).font(.system(size: 11.5)).foregroundStyle(Theme.text3)
                                    }
                                    Spacer()
                                    if app.settings.cacheMinutes == opt.value {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 20))
                                            .foregroundStyle(Theme.red)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .frame(height: 56)
                                .background {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(app.settings.cacheMinutes == opt.value ? Theme.red.opacity(0.14) : Color.white.opacity(0.05))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .strokeBorder(app.settings.cacheMinutes == opt.value ? Theme.red.opacity(0.8) : Theme.line, lineWidth: 1)
                                        }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    VStack(spacing: 0) {
                        Toggle(isOn: $app.settings.autoplayNext) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("自动连播下一集").font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text)
                                Text("当前集播完自动切下一集").font(.system(size: 11.5)).foregroundStyle(Theme.text3)
                            }
                        }
                        .tint(Theme.red)
                        .padding(.horizontal, 14)
                        .frame(height: 58)
                    }
                    .glass(radius: 16, fill: Color.white.opacity(0.05))
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 36)
            }
        }
    }
}
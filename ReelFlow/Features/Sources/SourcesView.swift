import SwiftUI

/// 站源管理（对应预览 `#page-sources`）：真实抓取 `.js.md5` → 识别 md5 → 校验脚本 → 判断类型（CatVod / CatPaw 站点包）
/// 支持添加（链接内嵌 Basic Auth）、启用/停用、检测、删除；全部持久化
struct SourcesView: View {
    @EnvironmentObject private var app: AppState
    var onBack: () -> Void

    @State private var checkingID: String?
    @State private var showAdd = false

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 12) {
                header
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 10) {
                        ForEach($app.sites) { $site in
                            SiteCardView(
                                site: $site,
                                isChecking: checkingID == site.id,
                                onCheck: { check(site) },
                                onDelete: { delete(site) }
                            )
                        }
                        Text("支持 .js.md5 / .js 格式猫源；链接可带 user:pass 基础认证。CatPaw 站点包需要内置 Node 运行时（当前版本已接入 TMDB 刮削与内置渲染链路）。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.text3)
                            .lineSpacing(3)
                            .padding(.horizontal, 6)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, Theme.Gap.pageH)
                    .padding(.bottom, 40)
                }
            }
            .padding(.top, 12)
        }
        .swipeBack { onBack() }
        .sheet(isPresented: $showAdd) {
            AddSourceView()
                .environmentObject(app)
                .presentationDetents([.large])
                .presentationCornerRadius(28)
                .presentationBackground(Color(hex: 0x160C09))
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .glass(radius: 20, fill: Color(hex: 0x28160F, alpha: 0.6))
            }
            .pressable(scale: 0.92)
            Text("站源管理").font(.system(size: 24, weight: .heavy)).foregroundStyle(Theme.text)
            Spacer()
            Button {
                showAdd = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                    Text("添加源")
                }
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Capsule().fill(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)))
            }
            .pressable(scale: 0.94)
        }
        .padding(.horizontal, Theme.Gap.pageH)
        .padding(.bottom, 4)
    }

    private func check(_ site: SiteSource) {
        guard checkingID == nil else { return }
        checkingID = site.id
        Task {
            let r = await SiteProbe.probe(urlString: site.url)
            app.updateSite(id: site.id) { s in
                s.lastStatus = r.message
                if let m = r.md5 { s.md5 = m }
                if let sc = r.script { s.script = sc }
                s.tags = [r.kind]
            }
            checkingID = nil
            ToastCenter.shared.show(r.message)
        }
    }

    private func delete(_ site: SiteSource) {
        withAnimation(Theme.spring) {
            app.deleteSite(id: site.id)
        }
        ToastCenter.shared.show("已删除 \(site.name)")
    }
}

private struct SiteCardView: View {
    @Binding var site: SiteSource
    let isChecking: Bool
    let onCheck: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(site.enabled ? Color(hex: 0x39D98A) : Color.white.opacity(0.25))
                    .frame(width: 8, height: 8)
                    .shadow(color: site.enabled ? Color(hex: 0x39D98A).opacity(0.7) : .clear, radius: 4)
                Text(site.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer()
                Toggle("", isOn: $site.enabled.animation(Theme.spring))
                    .labelsHidden()
                    .tint(Theme.red)
                    .scaleEffect(0.88)
            }
            Text(maskedURL(site.url))
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.text3)
                .lineLimit(1)
            if !site.tags.isEmpty {
                HStack(spacing: 6) {
                    ForEach(site.tags, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.text2)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                    }
                }
            }
            if let status = site.lastStatus, !status.isEmpty {
                Text(status)
                    .font(.system(size: 11.5))
                    .foregroundStyle(status.contains("失败") || status.contains("不一致") || status.contains("需要") ? Color(hex: 0xFFB27A) : Color(hex: 0x7FE6B1))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                actionButton(isChecking ? "检测中…" : "连通性检测", disabled: isChecking, action: onCheck)
                actionButton("删除", disabled: false, tint: Color(hex: 0xFF8D99), action: onDelete)
            }
        }
        .padding(14)
        .glass(radius: 18, fill: Color.white.opacity(0.055))
    }

    private func maskedURL(_ s: String) -> String {
        guard var comps = URLComponents(string: s), comps.password != nil else { return s }
        comps.password = "***"
        return comps.string ?? s
    }

    private func actionButton(_ title: String, disabled: Bool, tint: Color = Theme.text2, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(disabled ? Theme.text3 : tint)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(Capsule().fill(Color.white.opacity(0.07)))
                .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

private struct AddSourceView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var url: String = ""
    @State private var probing = false
    @State private var result: SiteProbe.Result?

    var body: some View {
        ZStack {
            Color(hex: 0x160C09).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("添加猫源").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.text)
                        Spacer()
                        GlassCircleButton(systemName: "xmark", size: 36) { dismiss() }
                    }
                    .padding(.top, 18)

                    input("源名称", "例如：「盘」猫爪", $name, keyboard: .default)
                    input("脚本地址", "https://user:pass@host/index.js.md5", $url, keyboard: .URL)

                    Button {
                        probe()
                    } label: {
                        HStack(spacing: 8) {
                            if probing { ProgressView().scaleEffect(0.7).tint(.white) }
                            else { Image(systemName: "antenna.radiowaves.left.and.right") }
                            Text(probing ? "正在抓取并校验 MD5…" : "检测并预览")
                                .font(.system(size: 14.5, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .glass(radius: 24, fill: Color.white.opacity(0.10))
                    }
                    .pressable(scale: 0.96)
                    .disabled(probing)

                    if let r = result {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(r.ok ? "通过" : "提示") · \(r.kind)").font(.system(size: 13, weight: .bold))
                                .foregroundStyle(r.ok ? Color(hex: 0x7FE6B1) : Color(hex: 0xFFB27A))
                            Text(r.message).font(.system(size: 12.5)).foregroundStyle(Theme.text)
                            if let m = r.md5 { Text("MD5: \(m)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.text3) }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.06)))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line, lineWidth: 1))
                    }

                    Button {
                        save()
                    } label: {
                        Text(result == nil ? "请先检测（或直接只校验地址）" : "保存并启用")
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(Capsule().fill(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)))
                            .opacity(result == nil ? 0.55 : 1)
                    }
                    .pressable(scale: 0.96)
                    .disabled(result == nil)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 36)
            }
        }
    }

    private func input(_ title: String, _ hint: String, _ text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.text2)
            TextField("", text: text, prompt: Text(hint).foregroundColor(Theme.text3))
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(.white)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(keyboard)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.07)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line, lineWidth: 1))
        }
    }

    private func probe() {
        guard !probing else { return }
        probing = true
        result = nil
        Task {
            let r = await SiteProbe.probe(urlString: url)
            result = r
            if name.isEmpty, let host = URL(string: url)?.host {
                name = "「盘」\(host)"
            }
            probing = false
        }
    }

    private func save() {
        guard let r = result else { return }
        let finalName = name.trimmingCharacters(in: .whitespaces).isEmpty ? "新站源" : name.trimmingCharacters(in: .whitespaces)
        let site = SiteSource(id: UUID().uuidString, name: finalName,
                              url: url.trimmingCharacters(in: .whitespaces),
                              enabled: true,
                              tags: [r.kind], md5: r.md5, api: nil, script: r.script,
                              lastStatus: r.message)
        app.addSite(site)
        ToastCenter.shared.show("已添加 \(finalName)")
        dismiss()
    }
}
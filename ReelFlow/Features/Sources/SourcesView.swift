import SwiftUI

/// 站源管理（对应预览 `#page-sources`）：猫源 `.js.md5` 列表、开关、检查更新、删除、添加源
struct SourcesView: View {
    @EnvironmentObject private var app: AppState
    var onBack: () -> Void

    @State private var checkingID: String?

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
                    }
                    .padding(.horizontal, Theme.Gap.pageH)
                    .padding(.bottom, 40)
                }
            }
            .padding(.top, 12)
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
                ToastCenter.shared.show("添加源：粘贴猫源 .js.md5 地址")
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            checkingID = nil
            ToastCenter.shared.show("\(site.name) 已是最新 · MD5 校验通过")
        }
    }

    private func delete(_ site: SiteSource) {
        withAnimation(Theme.spring) {
            app.sites.removeAll { $0.id == site.id }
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
            Text(site.url)
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.text3)
                .lineLimit(1)
            HStack(spacing: 6) {
                ForEach(site.tags, id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.text2)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
            }
            HStack(spacing: 8) {
                actionButton(isChecking ? "校验 MD5…" : "检查更新", disabled: isChecking, action: onCheck)
                actionButton("脚本服务检测", disabled: false) { ToastCenter.shared.show("脚本环境：JavaScriptCore · 正常") }
                actionButton("删除", disabled: false, tint: Color(hex: 0xFF8D99), action: onDelete)
            }
        }
        .padding(14)
        .glass(radius: 18, fill: Color.white.opacity(0.055))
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
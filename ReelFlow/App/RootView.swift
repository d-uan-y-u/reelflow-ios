import SwiftUI

/// 根视图：暖棕环境光 + 四个标签页 + 底部液态玻璃胶囊标签栏 + 详情推入层 + Toast
struct RootView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        ZStack {
            AmbientBackground()

            Group {
                switch app.tab {
                case .home:     HomeView()
                case .discover: DiscoverView()
                case .mine:     MineView()
                case .settings: SettingsView()
                }
            }
            .transition(.opacity)

            if !app.showDetail {
                TabBar()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if app.showDetail {
                DetailView()
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .opacity
                    ))
                    .zIndex(10)
            }

            ToastHost()
                .zIndex(100)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

/// 底部液态玻璃胶囊标签栏（对应预览 `.tabbar`：4 个 tab + 右侧独立圆形搜索钮）
struct TabBar: View {
    @EnvironmentObject private var app: AppState
    @State private var searchPresented = false
    @Namespace private var tabNS

    var body: some View {
        HStack(spacing: 9) {
            HStack(spacing: 0) {
                ForEach(AppTab.allCases, id: \.self) { t in
                    Button {
                        withAnimation(Theme.spring) { app.tab = t }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: t.icon)
                                .font(.system(size: 18, weight: .semibold))
                            Text(t.title)
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .foregroundStyle(app.tab == t ? Color.white : Theme.text2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background {
                            if app.tab == t {
                                Capsule(style: .continuous)
                                    .fill(Color.white.opacity(0.10))
                                    .matchedGeometryEffect(id: "tabpill", in: tabNS)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(5)
            .glass(radius: 34, fill: Color(hex: 0x2A1712, alpha: 0.62))

            Button {
                searchPresented = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .overlay(Circle().fill(Color.white.opacity(0.08)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                            .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 8)
                    }
            }
            .pressable(scale: 0.9)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .fullScreenCover(isPresented: $searchPresented) { SearchView() }
    }
}
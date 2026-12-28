import SwiftUI

/// 设计令牌：与预览 `index.html` 的 CSS 变量逐项对应。
/// 视觉基准机型为 iPhone 16 Pro Max（逻辑 440×956pt），所有间距为弹性布局，可在任意机型自适应。
enum Theme {

    // MARK: - 基础色
    static let red        = Color(hex: 0xEE3D50)   // 主红 / 选源胶囊 / 进度条
    static let redDeep    = Color(hex: 0xB41224)   // 红深
    static let bg         = Color(hex: 0x150B08)   // 屏幕底色
    static let bgDeep     = Color(hex: 0x0B0605)

    static let text       = Color.white.opacity(0.94)
    static let text2      = Color.white.opacity(0.66)
    static let text3      = Color.white.opacity(0.43)
    static let line       = Color.white.opacity(0.13)
    static let glassFill  = Color.white.opacity(0.09)
    static let cardFill   = Color.white.opacity(0.055)

    // 环境光（对应 .ambient 的 4 个径向 + 线性底）
    static let ambientBase = LinearGradient(
        colors: [Color(hex: 0x2A130D), Color(hex: 0x1B0C09), Color(hex: 0x130908)],
        startPoint: .top, endPoint: .bottom
    )

    // MARK: - 圆角 / 间距
    enum Radius {
        static let card: CGFloat     = 22
        static let panel: CGFloat    = 26
        static let pill: CGFloat     = 999
        static let sheet: CGFloat    = 28
        static let still: CGFloat    = 14
        static let search: CGFloat   = 24
    }
    enum Gap {
        static let pageH: CGFloat    = 16   // 页面左右边距
        static let section: CGFloat  = 22   // 区块间距
        static let row: CGFloat      = 10
    }
    /// 该元素是否是参照 440pt 基准宽度设计的：用 `Metrics.scaled(_:)` 可做轻微放大，不改变布局。
    static let designWidth: CGFloat = 440

    // MARK: - 动效
    /// 与 CSS `--ease-spring: cubic-bezier(.22,1,.36,1)` 近似的 iOS 弹簧
    static let spring    = Animation.spring(response: 0.42, dampingFraction: 0.82)
    /// 与 CSS `--ease-ios: cubic-bezier(.32,.72,0,1)` 近似的页面推入曲线
    static let easeIOS   = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.46)
    static let fast      = Animation.spring(response: 0.28, dampingFraction: 0.86)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

// MARK: - 玻璃材质
struct GlassBackground: ViewModifier {
    var radius: CGFloat = Theme.Radius.card
    var fill: Color = Theme.glassFill
    var stroke: Color = Theme.line

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(fill)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(colors: [Color.white.opacity(0.22), stroke], startPoint: .top, endPoint: .bottom),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(0.32), radius: 14, x: 0, y: 10)
            }
    }
}

extension View {
    func glass(radius: CGFloat = Theme.Radius.card,
               fill: Color = Theme.glassFill,
               stroke: Color = Theme.line) -> some View {
        modifier(GlassBackground(radius: radius, fill: fill, stroke: stroke))
    }
}

// MARK: - 按压回弹（对应 .press:active scale(.94)）
struct PressableButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.94
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(Theme.fast, value: configuration.isPressed)
    }
}

extension View {
    func pressable(scale: CGFloat = 0.94) -> some View {
        buttonStyle(PressableButtonStyle(scale: scale))
    }
}

// MARK: - 暖棕环境光背景（对应 .ambient 缓慢漂移的 4 团暖光）
struct AmbientBackground: View {
    @State private var drift = false
    @State private var drift2 = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height

            ZStack {
                Theme.ambientBase
                blob(0xB03A1C, 0.78, size: w * 0.92, x: -w * 0.08, y: -h * 0.02, dx: drift ? 14 : -10, dy: drift ? -8 : 8)
                blob(0xC45628, 0.62, size: w * 1.00, x: w * 0.38, y: h * 0.10, dx: drift ? -12 : 12, dy: drift2 ? 8 : -6)
                blob(0x601E14, 0.72, size: w * 0.86, x: w * 0.12, y: h * 0.48, dx: drift2 ? 10 : -10, dy: drift ? 10 : -10)
                blob(0x782C1A, 0.58, size: w * 1.02, x: -w * 0.14, y: h * 0.70, dx: drift ? -10 : 12, dy: drift2 ? -8 : 8)
                blob(0xFFA05A, 0.24, size: w * 0.60, x: w * 0.48, y: -h * 0.03, dx: drift2 ? -12 : 10, dy: 0)
            }
            .frame(width: w, height: h)
            .clipped()
            .onAppear {
                withAnimation(.easeInOut(duration: 16).repeatForever(autoreverses: true)) { drift = true }
                withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) { drift2 = true }
            }
        }
        .ignoresSafeArea()
    }

    private func blob(_ hex: UInt32, _ opacity: Double, size: CGFloat,
                      x: CGFloat, y: CGFloat, dx: CGFloat, dy: CGFloat) -> some View {
        Circle()
            .fill(Color(hex: hex, alpha: opacity))
            .frame(width: size, height: size)
            .blur(radius: 64)
            .offset(x: x + (drift2 ? dx : -dx), y: y + (drift ? dy : -dy))
    }
}
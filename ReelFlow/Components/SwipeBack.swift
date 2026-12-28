import SwiftUI
import UIKit

/// 全 App 通用「左边缘右滑返回」手势：
/// - 从左边缘 34pt 内起手、横向位移占优才接管，不与竖向滚动 / 横向胶囊条冲突
/// - 跟手位移 + 左侧阴影，松手按位移或预测速度判定返回，否则弹簧回弹
/// - 触发时带一次轻触觉反馈
struct SwipeBackModifier: ViewModifier {
    var enabled: Bool = true
    var onBack: () -> Void

    @State private var offset: CGFloat = 0
    @State private var dragging: Bool = false

    func body(content: Content) -> some View {
        GeometryReader { geo in
            content
                .offset(x: offset)
                .overlay(alignment: .leading) {
                    if offset > 1 {
                        Rectangle()
                            .fill(LinearGradient(colors: [Color.black.opacity(0.42), .clear],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(width: 26)
                            .offset(x: -26)
                            .allowsHitTesting(false)
                    }
                }
                .simultaneousGesture(dragGesture(width: max(1, geo.size.width)))
        }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 16, coordinateSpace: .global)
            .onChanged { v in
                guard enabled else { return }
                if !dragging {
                    guard v.startLocation.x <= 34,
                          abs(v.translation.width) > abs(v.translation.height) * 0.9 else { return }
                    dragging = true
                }
                withAnimation(.interactiveSpring(response: 0.2, dampingFraction: 0.9)) {
                    offset = max(0, v.translation.width)
                }
            }
            .onEnded { v in
                guard dragging else { return }
                dragging = false
                let shouldBack = v.translation.width > width * 0.28 || v.predictedEndTranslation.width > width * 0.52
                if shouldBack {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(Theme.easeIOS) { offset = width }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                        offset = 0
                        onBack()
                    }
                } else {
                    withAnimation(Theme.spring) { offset = 0 }
                }
            }
    }
}

extension View {
    /// 左边缘右滑返回（配合横向跟手位移）
    func swipeBack(enabled: Bool = true, onBack: @escaping () -> Void) -> some View {
        modifier(SwipeBackModifier(enabled: enabled, onBack: onBack))
    }
}
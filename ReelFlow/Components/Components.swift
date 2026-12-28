import SwiftUI

// MARK: - 远程图片（带渐变占位，加载完淡入）

struct RemoteImage: View {
    let url: String?
    var contentMode: ContentMode = .fill

    var body: some View {
        Color.clear
            .overlay {
                if let url, let u = URL(string: url) {
                    AsyncImage(url: u, transaction: Transaction(animation: .easeOut(duration: 0.25))) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().aspectRatio(contentMode: contentMode).transition(.opacity)
                        case .failure:
                            placeholder
                        case .empty:
                            placeholder
                        @unknown default:
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }
            }
            .clipped()
    }

    private var placeholder: some View {
        LinearGradient(colors: [Color.white.opacity(0.10), Color.white.opacity(0.04)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Image(systemName: "photo")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.25))
            }
    }
}

// MARK: - 通用小标签

struct TagChip: View {
    let text: String
    var tint: Color = Theme.red
    var selected: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(selected ? .white : Theme.text2)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background {
                Capsule(style: .continuous)
                    .fill(selected ? AnyShapeStyle(LinearGradient(colors: [Theme.red, Theme.redDeep], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Color.white.opacity(0.07)))
                    .overlay {
                        Capsule().strokeBorder(selected ? Color.white.opacity(0.18) : Theme.line, lineWidth: 1)
                    }
            }
    }
}

// MARK: - 圆形玻璃按钮（返回 / 收藏 / 更多）

struct GlassCircleButton: View {
    let systemName: String
    var size: CGFloat = 44
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .glass(radius: size / 2, fill: Color(hex: 0x28160F, alpha: 0.55))
        }
        .pressable(scale: 0.9)
    }
}

// MARK: - TMDB 剧集卡片（详情页下排 & 选集抽屉共用）

struct EpisodeCardView: View {
    let episode: Episode
    let isCurrent: Bool
    var showRaw: Bool = false
    var compact: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                stillView
                VStack(alignment: .leading, spacing: compact ? 4 : 6) {
                    titleRow
                    if showRaw && !compact {
                        rawBody
                    } else {
                        Text(episode.overview.isEmpty ? "暂无简介" : episode.overview)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.text2)
                            .lineSpacing(2.5)
                            .lineLimit(compact ? 2 : 3)
                            .multilineTextAlignment(.leading)
                        metaRow
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isCurrent ? Color.white.opacity(0.085) : Color.white.opacity(0.055))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(isCurrent ? Theme.red.opacity(0.85) : Theme.line,
                                          lineWidth: isCurrent ? 1.2 : 1)
                    }
                    .shadow(color: isCurrent ? Theme.red.opacity(0.22) : .clear, radius: 14, x: 0, y: 6)
            }
        }
        .buttonStyle(.plain)
    }

    private var stillView: some View {
        RemoteImage(url: episode.still)
            .frame(width: compact ? 96 : 104, height: compact ? 64 : 74)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                Text(String(format: "E%02d", episode.number))
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2.5)
                    .background(Capsule().fill(Theme.red.opacity(0.92)))
                    .padding(5)
            }
    }

    private var titleRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(String(format: "%02d", episode.number))
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(Theme.red)
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(Theme.red.opacity(0.16)))
            Text(episode.title)
                .font(.system(size: compact ? 14 : 15, weight: .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            if isCurrent { EqualizerIcon() }
            Spacer(minLength: 0)
        }
    }

    private var rawBody: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(episode.rawName ?? "")
                .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                .foregroundStyle(Color(hex: 0xFFC470))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            HStack(spacing: 6) {
                Text("→ 第\(String(format: "%02d", episode.number))集")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x7FE6B1))
                Text("· 已排序 · \(episode.title)")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.text3)
                    .lineLimit(1)
            }
        }
    }

    private var metaRow: some View {
        HStack(spacing: 6) {
            Text("TMDB")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(Color(hex: 0x7FD6FF))
                .padding(.horizontal, 5).padding(.vertical, 1.5)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color(hex: 0x3B82F6).opacity(0.22)))
            if let r = episode.runtime { Text("\(r) 分钟").font(.system(size: 10.5)).foregroundStyle(Theme.text3) }
            if let d = episode.airDate {
                Text("·").foregroundStyle(Theme.text3)
                Text("\(d) 播出").font(.system(size: 10.5)).foregroundStyle(Theme.text3)
            }
        }
    }
}

/// 正在播放集的跳动音柱
struct EqualizerIcon: View {
    @State private var phase = false
    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(Theme.red)
                    .frame(width: 2, height: phase ? CGFloat(6 + i * 4) : CGFloat(12 - i * 3))
                    .animation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true).delay(Double(i) * 0.12), value: phase)
            }
        }
        .frame(height: 12, alignment: .bottom)
        .onAppear { phase = true }
    }
}
import SwiftUI
import UIKit
import CryptoKit

// MARK: - 高速图片缓存（内存 NSCache + 磁盘缓存 + 后台位图预解码 + 淡入）

final class ImageCache {
    static let shared = ImageCache()

    private let mem = NSCache<NSString, UIImage>()
    private let diskDir: URL
    private let diskQueue = DispatchQueue(label: "com.qinghe.reelflow.imagecache", qos: .utility)
    private let session: URLSession

    private init() {
        mem.totalCostLimit = 160 * 1024 * 1024
        mem.countLimit = 400
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        diskDir = caches.appendingPathComponent("rf-image-cache", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
        let cfg = URLSessionConfiguration.default
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 25
        cfg.httpMaximumConnectionsPerHost = 8
        cfg.urlCache = URLCache(memoryCapacity: 64 * 1024 * 1024, diskCapacity: 512 * 1024 * 1024, diskPath: "rf-urlimg")
        session = URLSession(configuration: cfg)
    }

    private static func fileName(_ url: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(url.utf8)).map { String(format: "%02x", $0) }.joined()
        return digest + ".img"
    }

    func cached(_ url: String) -> UIImage? {
        if let m = mem.object(forKey: url as NSString) { return m }
        let file = diskDir.appendingPathComponent(Self.fileName(url))
        if let data = try? Data(contentsOf: file), let raw = UIImage(data: data) {
            let img = raw.preparingForDisplay() ?? raw
            mem.setObject(img, forKey: url as NSString, cost: data.count)
            return img
        }
        return nil
    }

    /// 同步取图（已经是缓存则立即返回，不阻塞网络）；供预取使用
    func prefetch(_ urls: [String]) {
        for u in urls where !u.isEmpty && cached(u) == nil {
            Task.detached(priority: .utility) { [weak self] in _ = await self?.load(u) }
        }
    }

    func load(_ url: String) async -> UIImage? {
        if let hit = cached(url) { return hit }
        guard let u = URL(string: url) else { return nil }
        var req = URLRequest(url: u)
        req.cachePolicy = .returnCacheDataElseLoad
        req.timeoutInterval = 12
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        do {
            let (data, _) = try await session.data(for: req)
            guard let raw = UIImage(data: data) else { return nil }
            let decoded = raw.preparingForDisplay() ?? raw
            mem.setObject(decoded, forKey: url as NSString, cost: data.count)
            let file = diskDir.appendingPathComponent(Self.fileName(url))
            diskQueue.async { try? data.write(to: file, options: .atomic) }
            return decoded
        } catch {
            return nil
        }
    }

    var cachedCountHint: String { "内存+磁盘双缓存" }

    func clear() {
        mem.removeAllObjects()
        try? FileManager.default.removeItem(at: diskDir)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)
    }
}

// MARK: - 远程图片（带渐变占位，加载完淡入；走高速缓存）

struct RemoteImage: View {
    let url: String?
    var contentMode: ContentMode = .fill
    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .transition(.opacity)
                } else {
                    placeholder
                }
            }
            .clipped()
            .task(id: url) {
                guard let url, !url.isEmpty else {
                    image = nil
                    return
                }
                if let hit = ImageCache.shared.cached(url) {
                    image = hit
                    return
                }
                let img = await ImageCache.shared.load(url)
                if !Task.isCancelled {
                    withAnimation(.easeOut(duration: 0.22)) { image = img }
                }
            }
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
/// TMDB 剧名 LOGO（透明底 PNG）：按高度自适应宽度，共享高速图片缓存，加载完自然出现
struct LogoImage: View {
    let url: String?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Color.clear.frame(width: 1, height: 1)
            }
        }
        .task(id: url) {
            guard let url, !url.isEmpty else {
                image = nil
                return
            }
            if let hit = ImageCache.shared.cached(url) {
                image = hit
                return
            }
            let img = await ImageCache.shared.load(url)
            if !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.25)) { image = img }
            }
        }
    }
}

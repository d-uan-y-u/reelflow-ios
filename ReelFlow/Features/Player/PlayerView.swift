import SwiftUI
import Combine
import AVFoundation
import UIKit

// MARK: - 播放内核（AVPlayer + 缓存缓冲区间 + 零容差精确定位 + 倍速不变调）

final class PlayerEngine: ObservableObject {
    let player = AVPlayer()

    @Published var time: Double = 0
    @Published var duration: Double = 0
    @Published var buffered: [ClosedRange<Double>] = []
    @Published var isPlaying: Bool = false
    @Published var isReady: Bool = false
    @Published var failed: Bool = false

    var onEnd: (() -> Void)?
    private var playbackRate: Float = 1.0
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObs: NSKeyValueObservation?
    private var bufferObs: NSKeyValueObservation?
    private var rateObs: NSKeyValueObservation?
    private var lastScrubSeek: CFTimeInterval = 0

    init() {
        player.actionAtItemEnd = .pause
        let iv = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: iv, queue: .main) { [weak self] t in
            guard let self else { return }
            let s = t.seconds
            if s.isFinite { self.time = max(0, s) }
            if let item = self.player.currentItem {
                let d = item.duration.seconds
                if d.isFinite && d > 0 { self.duration = d }
                self.refreshBuffered(item)
            }
        }
        rateObs = player.observe(\.rate, options: [.new]) { [weak self] p, _ in
            let playing = p.rate > 0.01
            DispatchQueue.main.async { self?.isPlaying = playing }
        }
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    /// 载入地址：按用户选择的缓存时长设置前瞻缓冲；就绪后按当前倍速起播
    func load(_ url: URL, cacheMinutes: Int, rate: Float = 1.0, startAt: Double = 0) {
        playbackRate = rate
        failed = false
        isReady = false
        time = 0
        duration = 0
        buffered = []
        let item = AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = cacheMinutes > 0 ? TimeInterval(cacheMinutes * 60) : 0
        item.canUseNetworkResourcesForLiveStreamingWhilePaused = true
        item.audioTimePitchAlgorithm = .timeDomain
        player.replaceCurrentItem(with: item)
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            self?.onEnd?()
        }
        statusObs = item.observe(\.status, options: [.new]) { [weak self] it, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if it.status == .readyToPlay {
                    self.isReady = true
                    self.failed = false
                    let d = it.duration.seconds
                    if d.isFinite && d > 0 { self.duration = d }
                    if startAt > 0 { self.seek(to: startAt, precise: true) }
                    self.player.playImmediately(atRate: max(0.5, self.playbackRate))
                } else if it.status == .failed {
                    self.failed = true
                    self.isReady = false
                }
            }
        }
        bufferObs = item.observe(\.loadedTimeRanges, options: [.new]) { [weak self] it, _ in
            DispatchQueue.main.async { self?.refreshBuffered(it) }
        }
    }

    /// 用户改了缓存时长：直接更新当前 item 的前瞻缓冲目标（不打断播放）
    func setBufferDuration(_ minutes: Int) {
        player.currentItem?.preferredForwardBufferDuration = minutes > 0 ? TimeInterval(minutes * 60) : 0
    }

    private func refreshBuffered(_ item: AVPlayerItem) {
        var ranges: [ClosedRange<Double>] = []
        for v in item.loadedTimeRanges {
            let r = v.timeRangeValue
            let s = r.start.seconds
            let d = r.duration.seconds
            if s.isFinite && d.isFinite && d > 0 {
                ranges.append(s...(s + d))
            }
        }
        if ranges != buffered { buffered = ranges }
    }

    func bufferedEnd(_ t: Double) -> Double {
        var end = t
        for r in buffered where r.lowerBound <= t + 0.6 && t <= r.upperBound + 0.6 {
            end = max(end, r.upperBound)
        }
        return end
    }

    func play() { player.playImmediately(atRate: max(0.5, playbackRate)) }
    func pause() { player.pause() }
    func toggle() { isPlaying ? pause() : play() }

    func seek(to t: Double, precise: Bool = true) {
        let upper = duration > 0 ? duration : t
        let clamped = max(0, min(t, upper))
        time = clamped
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        let tol = precise ? CMTime.zero : CMTime(seconds: 0.12, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: tol, toleranceAfter: tol)
    }

    /// 拖动进度条时的高频定位：60ms 节流 + 零容差；缓存区内几乎瞬时到位
    func scrub(to t: Double) {
        time = t
        let now = CACurrentMediaTime()
        if now - lastScrubSeek < 0.06 { return }
        lastScrubSeek = now
        let clamped = max(0, min(t, duration > 0 ? duration : t))
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// 倍速：切音轨不变调（timeDomain 算法），拖动/暂停都不会改坏播放状态
    func setRate(_ r: Float) {
        playbackRate = r
        if player.timeControlStatus == .playing || player.rate > 0.01 {
            player.rate = r
        }
    }

    func currentRate() -> Float { playbackRate }
}

// MARK: - AVPlayer 渲染层

final class PlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        playerLayer.videoGravity = .resizeAspect
        playerLayer.backgroundColor = UIColor.clear.cgColor
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> PlayerUIView {
        let v = PlayerUIView()
        v.playerLayer.player = player
        return v
    }
    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        if uiView.playerLayer.player !== player { uiView.playerLayer.player = player }
    }
}

// MARK: - 全屏播放页

/// 结构：画面层（AVPlayer 渲染 + 剧照兜底）→ 常驻左下角 TMDB 剧名 LOGO（控件打开大、关闭小并滑向左下角）
/// → 底部横排选集条 → 选集抽屉；左缘右滑 / 下滑关闭
struct PlayerView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    let episodes: [Episode]
    let title: String
    let logoURL: String?
    let sourceLabel: String

    @State private var index: Int
    @StateObject private var engine = PlayerEngine()
    @State private var showControls: Bool = true
    @State private var showSheet: Bool = false
    @State private var sheetSelection: Int = 0
    @State private var rateIndex: Int = 0
    @State private var dragPreview: Double? = nil
    @State private var boost2x: Bool = false
    @State private var subFlash: Bool = true

    private let rates: [Float] = [1.0, 1.25, 1.5, 2.0]
    /// 猫源未接入真实播放地址时使用的公开测试流（验证真播/缓冲条/流式拖动）
    static let demoStream = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_4x3/bipbop_4x3_variant.m3u8")!

    init(episodes: [Episode], startIndex: Int, title: String = "云初令",
         logoURL: String? = nil, sourceLabel: String = "夸克 · 木偶") {
        self.episodes = episodes
        self.title = title
        self.logoURL = logoURL
        self.sourceLabel = sourceLabel
        self._index = State(initialValue: max(0, min(startIndex, max(0, episodes.count - 1))))
    }

    private var current: Episode { episodes[min(index, max(0, episodes.count - 1))] }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            videoLayer

            if showControls {
                controlsLayer
                    .transition(.opacity)
            }

            // 常驻 TMDB LOGO：不随控件消失，控件开=放大，控件关=缩小并顺滑贴向左下角
            persistentLogo
                .zIndex(25)

            if showSheet {
                EpisodeSheetOverlay(
                    episodes: episodes,
                    currentIndex: index,
                    isPresented: $showSheet,
                    bottomInset: logoURL == nil ? 28 : 96,
                    onSelect: { i in
                        select(i)
                        withAnimation(Theme.easeIOS) { showSheet = false }
                    }
                )
                .zIndex(20)
                .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .onAppear {
            sheetSelection = index
            engine.onEnd = { [self] in
                if app.settings.autoplayNext { next() } else { engine.pause() }
            }
            loadCurrent()
            withAnimation(.easeInOut(duration: 0.35)) { subFlash = true }
        }
        .onDisappear { engine.pause() }
        .onChange(of: app.settings.cacheMinutes) { _, newValue in
            engine.setBufferDuration(newValue)
        }
        .simultaneousGesture(dismissGesture)
    }

    // MARK: - 画面层（真实 AVPlayer + 剧照兜底，不黑屏）

    private var videoLayer: some View {
        ZStack {
            RemoteImage(url: current.still, contentMode: .fit)
                .ignoresSafeArea()
            PlayerLayerView(player: engine.player)
                .ignoresSafeArea()
            LinearGradient(stops: [
                .init(color: Color.black.opacity(0.55), location: 0),
                .init(color: Color.clear, location: 0.24),
                .init(color: Color.clear, location: 0.60),
                .init(color: Color.black.opacity(0.80), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(Theme.spring) { showControls.toggle() }
        }
        .onLongPressGesture(minimumDuration: 0.35, maximumDistance: 44, pressing: { pressing in
            guard !showSheet else { return }
            boost2x = pressing
            engine.setRate(pressing ? 2.0 : rates[rateIndex])
        }, perform: {})
    }

    // MARK: - 常驻 LOGO

    @ViewBuilder
    private var persistentLogo: some View {
        if let logoURL, !logoURL.isEmpty {
            let active = showControls || showSheet
            VStack {
                Spacer(minLength: 0)
                HStack {
                    LogoImage(url: logoURL)
                        .frame(height: 46)
                        .scaleEffect(active ? 1.0 : 0.58, anchor: .bottomLeading)
                        .opacity(active ? 1.0 : 0.94)
                        .shadow(color: .black.opacity(0.65), radius: 12, x: 0, y: 4)
                        .padding(.leading, active ? 20 : 16)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, showSheet ? 24 : (showControls ? 214 : 28))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .allowsHitTesting(false)
            .animation(Theme.spring, value: showControls)
            .animation(Theme.spring, value: showSheet)
        }
    }

    // MARK: - 控件层

    private var controlsLayer: some View {
        VStack(spacing: 0) {
            topBar
            Spacer()
            centerPlayButton
            Spacer()
            VStack(spacing: 11) {
                seekBar
                timeRow
                controlRow
                EpisodeStripView(episodes: episodes, currentIndex: index) { i in
                    withAnimation(Theme.easeIOS) {
                        sheetSelection = i
                        showSheet = true
                    }
                }
                .padding(.horizontal, -16)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            GlassCircleButton(systemName: "chevron.down", size: 42) {
                dismiss()
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(String(format: "第%02d集 · %@", current.number, current.title))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("\(title) · \(sourceLabel) · 缓存 \(cacheTitle)")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.text2)
                    .lineLimit(1)
            }
            Spacer()
            if boost2x {
                Text("2.0x 倍速中")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Theme.red.opacity(0.85)))
            }
            GlassCircleButton(systemName: "airplayvideo", size: 42) { ToastCenter.shared.show("选择投屏设备") }
            GlassCircleButton(systemName: "ellipsis", size: 42) { showCacheSheet() }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
    }

    private var centerPlayButton: some View {
        Button {
            withAnimation(Theme.fast) { engine.toggle() }
        } label: {
            Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 76, height: 76)
                .background(Circle().fill(Color.black.opacity(0.35)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                .opacity(engine.isPlaying ? 0 : 1)
                .animation(.easeInOut(duration: 0.2), value: engine.isPlaying)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 进度条 + 缓存条

    private var effectiveDuration: Double {
        engine.duration > 1 ? engine.duration : max(1, Double(current.runtime ?? 45) * 60)
    }

    private var seekBar: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let dur = effectiveDuration
            let shown = dragPreview ?? engine.time
            let pct = max(0, min(1, shown / dur))
            let knob: CGFloat = dragPreview == nil ? 13 : 18
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.20)).frame(height: 4)
                // 缓存条（已缓冲区间）
                ForEach(Array(engine.buffered.enumerated()), id: \.offset) { _, r in
                    let x0 = max(0, min(1, r.lowerBound / dur)) * w
                    let x1 = max(0, min(1, r.upperBound / dur)) * w
                    Capsule()
                        .fill(Color.white.opacity(0.42))
                        .frame(width: max(0, x1 - x0), height: 4)
                        .offset(x: x0)
                }
                Capsule().fill(Color.white.opacity(0.96)).frame(width: w * pct, height: 4)
                Circle()
                    .fill(.white)
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.45), radius: 5, x: 0, y: 2)
                    .offset(x: w * pct - knob / 2)
            }
            .frame(height: 24)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        let x = max(0, min(w, v.location.x))
                        let t = Double(x / w) * dur
                        dragPreview = t
                        engine.scrub(to: t)
                    }
                    .onEnded { v in
                        let x = max(0, min(w, v.location.x))
                        let t = Double(x / w) * dur
                        dragPreview = nil
                        engine.seek(to: t, precise: true)
                        if showControls {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                if !showSheet && showControls { engine.play() }
                            }
                        }
                    }
            )
            .animation(.easeOut(duration: 0.12), value: dragPreview)
        }
        .frame(height: 24)
    }

    private var timeRow: some View {
        HStack(spacing: 8) {
            Text(fmt(dragPreview ?? engine.time))
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
            Spacer()
            if engine.isReady && engine.bufferedEnd(engine.time) > engine.time + 0.5 && engine.duration > 0 {
                HStack(spacing: 4) {
                    Circle().fill(Color.white.opacity(0.5)).frame(width: 5, height: 5)
                    Text("已缓存 \(fmt(engine.bufferedEnd(engine.time)))")
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                }
                .foregroundStyle(Theme.text2)
                Spacer()
            }
            if dragPreview != nil {
                Text("松手即定位 · 零容差")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x7FE6B1))
                Spacer()
            }
            Text(fmt(effectiveDuration))
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.text2)
        }
    }

    private var cacheTitle: String {
        let m = app.settings.cacheMinutes
        switch m {
        case 0: return "整集"
        case 60: return "60 分"
        default: return "\(m) 分"
        }
    }

    // MARK: - 控制按钮行

    private var controlRow: some View {
        HStack(spacing: 0) {
            Button { withAnimation(Theme.fast) { engine.toggle() } } label: {
                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 19, weight: .bold))
                    .frame(width: 42, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Button { next() } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 42, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            Button {
                withAnimation(Theme.easeIOS) {
                    sheetSelection = index
                    showSheet = true
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "list.bullet.rectangle")
                    Text("选集").font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 13).padding(.vertical, 9)
                .glass(radius: 18, fill: Color.white.opacity(0.14))
            }
            .pressable(scale: 0.93)

            Spacer(minLength: 4)

            // 缓存时长（自己选，立即生效）
            Menu {
                ForEach(cacheOptions, id: \.value) { opt in
                    Button {
                        app.settings.cacheMinutes = opt.value
                        engine.setBufferDuration(opt.value)
                        ToastCenter.shared.show("缓存时长：\(opt.title)\(opt.value == 0 ? "（自动缓冲至整集）" : "")")
                    } label: {
                        Label(opt.title + (app.settings.cacheMinutes == opt.value ? "  ✓" : ""),
                              systemImage: opt.value == 0 ? "infinity" : "arrow.down.to.line")
                    }
                }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.down.circle")
                    Text(cacheTitle).font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 9).padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(0.13)))
            }

            Spacer(minLength: 4)

            Button {
                rateIndex = (rateIndex + 1) % rates.count
                engine.setRate(rates[rateIndex])
                ToastCenter.shared.show(String(format: "倍速 %.2gx", Double(rates[rateIndex])))
            } label: {
                Text(String(format: "%.2gx", Double(rates[rateIndex])))
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 46, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Button { ToastCenter.shared.show(engine.isReady ? "已全屏铺满" : "正在缓冲首帧…") } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 38, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
    }

    private let cacheOptions: [(title: String, value: Int)] = [
        ("5 分钟", 5), ("15 分钟", 15), ("30 分钟", 30), ("60 分钟", 60), ("整集", 0)
    ]

    private var dismissGesture: some Gesture {
        DragGesture(minimumDistance: 30, coordinateSpace: .global)
            .onEnded { v in
                guard !showSheet else { return }
                let dx = v.translation.width
                let dy = v.translation.height
                let h = UIScreen.main.bounds.height
                if v.startLocation.x <= 34 && dx > 90 && abs(dx) > abs(dy) * 1.3 {
                    dismiss()
                } else if v.startLocation.y < h * 0.62 && dy > 120 && abs(dy) > abs(dx) * 1.2 {
                    dismiss()
                }
            }
    }

    private func showCacheSheet() {
        ToastCenter.shared.show("缓存时长在下方「缓存」按钮里选择 · 当前 \(cacheTitle)")
    }

    // MARK: - 选集 / 切集

    private func select(_ i: Int) {
        let clamped = max(0, min(i, episodes.count - 1))
        index = clamped
        dragPreview = nil
        subFlash.toggle()
        loadCurrent()
        ToastCenter.shared.show(String(format: "已切至 第%02d集 · %@", current.number, current.title))
    }

    private func loadCurrent() {
        let ep = current
        let url: URL
        if let s = ep.playURL, s.lowercased().hasPrefix("http"), let u = URL(string: s) {
            url = u
        } else {
            url = Self.demoStream
        }
        engine.load(url, cacheMinutes: app.settings.cacheMinutes, rate: rates[rateIndex])
    }

    private func next() {
        select((index + 1) % max(1, episodes.count))
    }

    private func fmt(_ s: Double) -> String {
        let v = Int(max(0, s.isFinite ? s : 0))
        if v >= 3600 {
            return String(format: "%d:%02d:%02d", v / 3600, (v % 3600) / 60, v % 60)
        }
        return String(format: "%02d:%02d", v / 60, v % 60)
    }
}

// MARK: - 底部横排选集条（对应 `.strip`）

struct EpisodeStripView: View {
    let episodes: [Episode]
    let currentIndex: Int
    let onTap: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(episodes.enumerated()), id: \.element.id) { i, ep in
                        Button {
                            onTap(i)
                        } label: {
                            HStack(spacing: 7) {
                                RemoteImage(url: ep.still)
                                    .frame(width: 62, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(alignment: .bottomLeading) {
                                        Text(String(format: "E%02d", ep.number))
                                            .font(.system(size: 8.5, weight: .heavy))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 4).padding(.vertical, 1.5)
                                            .background(Capsule().fill(Theme.red.opacity(0.95)))
                                            .padding(3)
                                    }
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(ep.title)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(String(format: "第%02d集", ep.number))
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(Theme.text3)
                                }
                            }
                            .padding(6)
                            .frame(width: 148, alignment: .leading)
                            .background {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(i == currentIndex ? Color.white.opacity(0.16) : Color.white.opacity(0.07))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(i == currentIndex ? Theme.red : Color.white.opacity(0.10),
                                                          lineWidth: i == currentIndex ? 1.4 : 1)
                                    }
                            }
                        }
                        .buttonStyle(.plain)
                        .id(i)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
            .onAppear {
                proxy.scrollTo(currentIndex, anchor: .center)
            }
            .onChange(of: currentIndex) { _, newValue in
                withAnimation(Theme.easeIOS) { proxy.scrollTo(newValue, anchor: .center) }
            }
        }
    }
}

// MARK: - 选集抽屉（对应 `#sheetEp`：TMDB 逐集详情）

struct EpisodeSheetOverlay: View {
    let episodes: [Episode]
    let currentIndex: Int
    @Binding var isPresented: Bool
    var bottomInset: CGFloat = 28
    let onSelect: (Int) -> Void

    @State private var dragOffset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(Theme.easeIOS) { isPresented = false }
                }

            VStack(spacing: 0) {
                Capsule().fill(Color.white.opacity(0.30))
                    .frame(width: 48, height: 5)
                    .padding(.top, 10)
                    .padding(.bottom, 12)

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("选集").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.text)
                        Text("第 1 季 · TMDB 刮削 \(episodes.count)/\(episodes.count) 集 · 自动按集号排序")
                            .font(.system(size: 12)).foregroundStyle(Theme.text3)
                    }
                    Spacer()
                    GlassCircleButton(systemName: "xmark", size: 36) {
                        withAnimation(Theme.easeIOS) { isPresented = false }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 12)

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 9) {
                        ForEach(Array(episodes.enumerated()), id: \.element.id) { i, ep in
                            EpisodeCardView(episode: ep, isCurrent: i == currentIndex, compact: true) {
                                onSelect(i)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, bottomInset)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: 620)
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 28, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 28, style: .continuous)
                    .fill(Color(hex: 0x1E110D))
                    .overlay {
                        UnevenRoundedRectangle(topLeadingRadius: 28, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 28, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    }
                    .ignoresSafeArea(edges: .bottom)
            }
            .offset(y: max(0, dragOffset))
            .gesture(
                DragGesture()
                    .onChanged { v in dragOffset = max(0, v.translation.height) }
                    .onEnded { v in
                        if v.translation.height > 110 {
                            withAnimation(Theme.easeIOS) { isPresented = false }
                        }
                        withAnimation(Theme.spring) { dragOffset = 0 }
                    }
            )
        }
    }
}
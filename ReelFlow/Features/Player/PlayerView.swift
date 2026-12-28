import SwiftUI
import Combine

/// 全屏播放页（对应预览 `#view-player`）
/// 底部一横排选集条 → 点开底部抽屉（TMDB 逐集详情：剧照 + 集名 + 简介）
/// 注：当前画面用剧照占位演示 UI 动效；接入真实源后把 `PlayerSurface` 换成 AVPlayer / mpv 渲染层即可。
struct PlayerView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    let episodes: [Episode]
    @State private var index: Int
    @State private var playing: Bool = true
    @State private var showControls: Bool = true
    @State private var showSheet: Bool = false
    @State private var currentTime: Double = 756
    @State private var duration: Double = 2710
    @State private var subFlash: Bool = false
    @State private var sheetSelection: Int = 0

    private let subtitles = [
        "云初：若有来生，我必让背叛者血债血偿。",
        "云初：这一局，我不会再输。",
        "楚翊：你究竟想做什么？",
        "云初：我要他们，一样一样还回来。"
    ]

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(episodes: [Episode], startIndex: Int) {
        self.episodes = episodes
        self._index = State(initialValue: max(0, min(startIndex, max(0, episodes.count - 1))))
    }

    private var current: Episode { episodes[min(index, episodes.count - 1)] }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            videoSurface

            if showControls {
                controlsLayer
                    .transition(.opacity)
            }
            subtitleLine

            if showSheet {
                EpisodeSheetOverlay(
                    episodes: episodes,
                    currentIndex: index,
                    isPresented: $showSheet,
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
        .onReceive(timer) { _ in
            guard playing, !showSheet, app.settings.autoplayNext || currentTime < duration else { return }
            if playing {
                currentTime += 1
                if currentTime >= duration { next() }
            }
        }
        .onAppear {
            sheetSelection = index
            withAnimation(.easeInOut(duration: 0.35)) { subFlash = true }
        }
    }

    // MARK: - 画面层（占位）

    private var videoSurface: some View {
        ZStack {
            RemoteImage(url: current.still)
                .ignoresSafeArea()
            // 电影感暗角 / 上下压暗
            LinearGradient(stops: [
                .init(color: Color.black.opacity(0.62), location: 0),
                .init(color: Color.clear, location: 0.22),
                .init(color: Color.clear, location: 0.62),
                .init(color: Color.black.opacity(0.78), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(Theme.fast) { showControls.toggle() }
        }
    }

    private var subtitleLine: some View {
        VStack {
            Spacer()
            Text(subtitles[index % subtitles.count])
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.9), radius: 6, x: 0, y: 1)
                .padding(.horizontal, 26)
                .padding(.bottom, showControls ? 316 : 120)
                .opacity(subFlash ? 1 : 0)
                .animation(.easeInOut(duration: 0.45), value: subFlash)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .allowsHitTesting(false)
    }

    // MARK: - 控件层

    private var controlsLayer: some View {
        VStack(spacing: 0) {
            topBar
            Spacer()
            centerPlayButton
            Spacer()
            VStack(spacing: 12) {
                seekBar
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
                Text("云初令 · 4K HDR · 夸克 · 木偶")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.text2)
            }
            Spacer()
            GlassCircleButton(systemName: "airplayvideo", size: 42) { ToastCenter.shared.show("选择投屏设备") }
            GlassCircleButton(systemName: "ellipsis", size: 42) { ToastCenter.shared.show("更多播放设置") }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
    }

    private var centerPlayButton: some View {
        Button {
            withAnimation(Theme.fast) { playing.toggle() }
        } label: {
            Image(systemName: playing ? "pause.fill" : "play.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 76, height: 76)
                .background(Circle().fill(Color.black.opacity(0.35)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                .opacity(playing ? 0 : 1)
                .animation(.easeInOut(duration: 0.2), value: playing)
        }
        .buttonStyle(.plain)
    }

    private var seekBar: some View {
        VStack(spacing: 5) {
            GeometryReader { geo in
                let pct = max(0, min(1, currentTime / max(1, duration)))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.22)).frame(height: 4)
                    Capsule().fill(Color.white.opacity(0.92)).frame(width: geo.size.width * pct, height: 4)
                    Circle()
                        .fill(.white)
                        .frame(width: 13, height: 13)
                        .shadow(color: .black.opacity(0.4), radius: 4, x: 0, y: 2)
                        .offset(x: geo.size.width * pct - 6.5)
                }
                .frame(height: 18)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    currentTime = Double(max(0, min(1, v.location.x / geo.size.width))) * duration
                })
            }
            .frame(height: 18)

            HStack {
                Text(fmt(currentTime)).font(.system(size: 11.5, weight: .medium)).monospacedDigit()
                Spacer()
                Text("-\(fmt(max(0, duration - currentTime)))").font(.system(size: 11.5, weight: .medium)).monospacedDigit()
            }
            .foregroundStyle(Theme.text2)
        }
    }

    private var controlRow: some View {
        HStack {
            Button { withAnimation(Theme.fast) { playing.toggle() } } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill")
                    .font(.system(size: 19, weight: .bold))
                    .frame(width: 44, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Button { next() } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Spacer()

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
                .padding(.horizontal, 14).padding(.vertical, 9)
                .glass(radius: 18, fill: Color.white.opacity(0.14))
            }
            .pressable(scale: 0.93)

            Spacer()

            Button { ToastCenter.shared.show("倍速 1.0x") } label: {
                Text("1.0x").font(.system(size: 13.5, weight: .semibold))
                    .frame(width: 48, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Button { ToastCenter.shared.show("已切换横屏铺满") } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
    }

    private func select(_ i: Int) {
        index = max(0, min(i, episodes.count - 1))
        currentTime = 0
        subFlash.toggle()
        ToastCenter.shared.show(String(format: "已切至 第%02d集 · %@", current.number, current.title))
    }

    private func next() {
        select((index + 1) % episodes.count)
    }

    private func fmt(_ s: Double) -> String {
        let v = Int(s)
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
                    .padding(.bottom, 28)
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
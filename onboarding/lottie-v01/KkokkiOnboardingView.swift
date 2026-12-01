//  KkokkiOnboardingView.swift
//  꼬끼오 온보딩 (AUTH-02-001 → 002) — 캔버스 프로토타입과 같은 타이밍/값.
//
//  Layers (back → front)
//    1. kkokki_background.json  — scene-1 gradient → #FFED76 (plays once on tap)
//    2. Titles (SwiftUI)
//    3. Speech bubbles (SwiftUI) — loop until tap, then knocked off-screen from where they are
//    4. kkokki_character.json   — shadow, character, thud fx, smile flares
//                                 markers: "intro" (0–264f, once) → "idle_loop" (264–600f, loop)
//
//  Requirements: iOS 17+, lottie-ios 4.4+ (SPM: https://github.com/airbnb/lottie-ios)
//  Fonts in the app bundle + Info.plist (UIAppFonts): OkDanDan-Bold.ttf, Pretendard-Bold.otf
//  Design canvas: 402 × 874 pt, scaled to the screen width.

import SwiftUI
import Lottie

// MARK: - Scene

struct KkokkiOnboardingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var start = Date()
    @State private var tapDate: Date?
    @State private var bgMode: LottiePlaybackMode = .paused(at: .frame(0))
    @State private var charMode: LottiePlaybackMode = .paused(at: .frame(0))
    @State private var title1Gone = false
    @State private var title2Shown = false

    var onFinished: (() -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / Design.width
            ZStack(alignment: .topLeading) {
                LottieView(animation: .named("kkokki_background"))
                    .playbackMode(bgMode)
                    .resizable()
                    .frame(width: Design.width, height: Design.height)

                titles

                BubbleLayer(start: start, tapDate: tapDate, reduceMotion: reduceMotion)

                LottieView(animation: .named("kkokki_character"))
                    .playbackMode(charMode)
                    .animationDidFinish { completed in
                        // intro finished → loop the idle segment forever
                        if completed, tapDate != nil {
                            charMode = .playing(.marker("idle_loop", loopMode: .loop))
                            onFinished?()
                        }
                    }
                    .resizable()
                    .frame(width: Design.width, height: Design.height)
                    .allowsHitTesting(false)
                    .accessibilityLabel("닭 캐릭터 꼬끼가 떨어져 엉덩방아를 찧었다가 앉은 채로 눈웃음 지으며 손을 흔들어요")
            }
            .frame(width: Design.width, height: Design.height, alignment: .topLeading)
            .clipped()
            .scaleEffect(scale, anchor: .topLeading)
            .contentShape(Rectangle())
            .onTapGesture { go() }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(tapDate == nil ? .isButton : [])
            .accessibilityHint(tapDate == nil ? "화면을 탭하면 다음 장면으로 넘어가요" : "")
        }
        .ignoresSafeArea()
    }

    private var titles: some View {
        ZStack(alignment: .topLeading) {
            title("할 건 많은데\n하루가 너무 짧지 않나요?")
                .opacity(title1Gone ? 0 : 1)
                .offset(y: title1Gone ? -8 : 0)
            title("친구와 함께 일어나면\n아침이 더 길어져요")
                .opacity(title2Shown ? 1 : 0)
                .offset(y: title2Shown ? 0 : 12)
        }
        .offset(x: 18, y: 138)
    }

    private func title(_ s: String) -> some View {
        Text(s)
            .font(.custom("Pretendard-Bold", size: 26))
            .lineSpacing(35 - 31)                 // Figma line-height 35 (Pretendard 26pt ≈ 31pt natural)
            .foregroundStyle(Color(hex: 0x111111))
            .frame(width: 366, alignment: .leading)
    }

    private func go() {
        guard tapDate == nil else { return }
        tapDate = Date()
        if reduceMotion {
            title1Gone = true; title2Shown = true
            bgMode = .paused(at: .progress(1))
            charMode = .playing(.marker("idle_loop", loopMode: .loop))
            return
        }
        bgMode = .playing(.fromProgress(0, toProgress: 1, loopMode: .playOnce))
        charMode = .playing(.fromMarker("intro", toMarker: "idle_loop", playEndMarkerFrame: false, loopMode: .playOnce))
        withAnimation(.timingCurve(0.42, 0, 1, 1, duration: 0.35).delay(0.05)) { title1Gone = true }
        withAnimation(.timingCurve(0.2, 0.7, 0.3, 1, duration: 0.5).delay(0.75)) { title2Shown = true }
    }
}

enum Design {
    static let width: CGFloat = 402
    static let height: CGFloat = 874
}

// MARK: - Speech bubbles

private struct RowSpec {
    let top: CGFloat
    let left: CGFloat
    let leftward: Bool
    let duration: Double      // seconds for one full set to scroll past
    let phase: Double         // seconds already scrolled at start (CSS negative delay)
    let knockBase: Double     // seconds after the tap when this row starts falling
    let texts: [String]
}

private enum Copy {
    static let weekend = "주말엔 눈 뜨면 벌써 점심"
    static let exam = "시험 때마다 또 벼락치기"
    static let vacation = "방학이라 오후에 일어났어"
    static let essay = "자소서는 내일 아침부터..."
    static let workout = "운동해야 하는데... 시간이 없네"
    static let work = "퇴근하면 벌써 밤이야"
}

private let rows: [RowSpec] = [
    RowSpec(top: 267, left: -31,  leftward: true,  duration: 34, phase: 9,  knockBase: 0.36, texts: [Copy.weekend, Copy.exam, Copy.work]),
    RowSpec(top: 352, left: 46,   leftward: false, duration: 40, phase: 14, knockBase: 0.43, texts: [Copy.vacation, Copy.essay, Copy.weekend]),
    RowSpec(top: 437, left: -119, leftward: true,  duration: 31, phase: 4,  knockBase: 0.50, texts: [Copy.vacation, Copy.essay, Copy.exam]),
    RowSpec(top: 522, left: -8,   leftward: false, duration: 37, phase: 20, knockBase: 0.57, texts: [Copy.workout, Copy.work, Copy.vacation]),
]

private struct BubbleLayer: View {
    let start: Date
    let tapDate: Date?
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(paused: reduceMotion && tapDate != nil)) { ctx in
            let sinceTap = tapDate.map { ctx.date.timeIntervalSince($0) }
            let hidden = sinceTap.map { reduceMotion || $0 >= 1.6 } ?? false
            ZStack(alignment: .topLeading) {
                ForEach(rows.indices, id: \.self) { ri in
                    BubbleRow(ri: ri, spec: rows[ri],
                              elapsed: reduceMotion ? 0 : ctx.date.timeIntervalSince(start),
                              sinceTap: sinceTap)
                }
            }
            .opacity(hidden ? 0 : 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct BubbleRow: View {
    let ri: Int
    let spec: RowSpec
    let elapsed: Double
    let sinceTap: Double?
    @State private var setWidth: CGFloat = 0

    var body: some View {
        let t = elapsed + spec.phase
        let frac = (t.truncatingRemainder(dividingBy: spec.duration)) / spec.duration
        let shift = setWidth + 12                                    // one set + the gap → seamless loop
        let x = spec.leftward ? -shift * frac : -shift * (1 - frac)
        let all = spec.texts + spec.texts

        HStack(alignment: .top, spacing: 12) {
            ForEach(all.indices, id: \.self) { i in
                let k = Knock(ri: ri, i: i, base: spec.knockBase)
                let f = k.pose(sinceTap: sinceTap)
                SpeechBubble(text: all[i])
                    .rotationEffect(.degrees(f.rotation))
                    .offset(x: f.dx, y: f.dy)
            }
        }
        .fixedSize()
        .background(alignment: .topLeading) {
            // measure one set (3 bubbles + 2 gaps) for the loop distance
            HStack(spacing: 12) { ForEach(spec.texts, id: \.self) { SpeechBubble(text: $0) } }
                .fixedSize()
                .hidden()
                .background(GeometryReader { g in Color.clear.preference(key: WidthKey.self, value: g.size.width) })
        }
        .onPreferenceChange(WidthKey.self) { setWidth = $0 }
        .offset(x: spec.left + x, y: spec.top)
    }
}

private struct WidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Per-bubble fall after the tap (same pseudo-random values as the canvas).
private struct Knock {
    let dx: Double, rotation: Double, delay: Double

    init(ri: Int, i: Int, base: Double) {
        let seed = sin(Double(ri + 1) * 12.9898 + Double(i + 1) * 78.233) * 43758.5453
        let rnd = seed - floor(seed)
        let sign: Double = (i + ri) % 2 == 0 ? 1 : -1
        dx = sign * (20 + rnd * 70)
        rotation = sign * (14 + rnd * 38)
        delay = base + rnd * 0.14
    }

    /// 0–16 %: small hop up (ease-out) · 16–100 %: drop 900pt while drifting + rotating (ease-in). Duration 0.85 s.
    func pose(sinceTap: Double?) -> (dx: Double, dy: Double, rotation: Double) {
        guard let s = sinceTap else { return (0, 0, 0) }
        let p = min(max((s - delay) / 0.85, 0), 1)
        guard p > 0 else { return (0, 0, 0) }
        if p < 0.16 {
            let e = CubicBezier(0.2, 0.7, 0.4, 1).y(p / 0.16)
            return (dx * 0.12 * e, -20 * e, rotation * 0.25 * e)
        }
        let e = CubicBezier(0.55, 0, 1, 0.6).y((p - 0.16) / 0.84)
        return (dx * 0.12 + (dx - dx * 0.12) * e, -20 + (900 + 20) * e, rotation * 0.25 + (rotation * 0.75) * e)
    }
}

// MARK: - Speech bubble (Figma 1451:12943)

struct SpeechBubble: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.custom("OkDanDan-Bold", size: 28))
            .tracking(-1.68)
            .foregroundStyle(Color(hex: 0x6B6B6B))
            .lineLimit(1)
            .fixedSize()
            .frame(height: 30)
            .padding(.horizontal, 16)          // cap 14 + content padding 2
            .padding(.top, 11)
            .padding(.bottom, 12)              // body height 53
            .background(BubbleShape().fill(.white).shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 4))
            .padding(.bottom, 8)               // tail (9pt, overlaps body 1pt) → row height 61
    }
}

/// Cap Left 14×53 + body + Cap Right 14×53, tail 17×9 at x 34 (overlapping the body by 1pt).
struct BubbleShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h: CGFloat = 53
        p.addLines([CGPoint(x: 0, y: 44.9238), CGPoint(x: 14, y: h), CGPoint(x: 14, y: 0), CGPoint(x: 8.16667, y: 4.54286), CGPoint(x: 0, y: 16.1524)])
        p.closeSubpath()
        p.addRect(CGRect(x: 13.5, y: 0, width: w - 27, height: h))
        let x0 = w - 14
        p.addLines([CGPoint(x: x0, y: 0), CGPoint(x: x0 + 14, y: 8.07619), CGPoint(x: x0 + 14, y: 36.8476), CGPoint(x: x0 + 5.83333, y: 48.4571), CGPoint(x: x0, y: h)])
        p.closeSubpath()
        p.addLines([CGPoint(x: 37, y: 61), CGPoint(x: 34, y: 52), CGPoint(x: 51, y: 52)])
        p.closeSubpath()
        return p.offsetBy(dx: r.minX, dy: r.minY)
    }
}

// MARK: - Helpers

/// CSS cubic-bezier(x1, y1, x2, y2) evaluated at progress x.
struct CubicBezier {
    let x1, y1, x2, y2: Double
    init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) { self.x1 = x1; self.y1 = y1; self.x2 = x2; self.y2 = y2 }
    private func b(_ t: Double, _ a: Double, _ c: Double) -> Double { 3 * a * t * (1 - t) * (1 - t) + 3 * c * t * t * (1 - t) + t * t * t }
    func y(_ x: Double) -> Double {
        var lo = 0.0, hi = 1.0, t = x
        for _ in 0..<24 { t = (lo + hi) / 2; if b(t, x1, x2) < x { lo = t } else { hi = t } }
        return b(t, y1, y2)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

#Preview { KkokkiOnboardingView() }

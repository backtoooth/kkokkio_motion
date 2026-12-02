//
//  BorderSweep.swift
//  꼬끼오 · E21 v2 borderSweep — 미션 CTA 버튼 테두리 빛줄기
//
//  버튼이 살짝 커진 뒤(1.025) 흰 빛줄기가 오른쪽 가운데에서 시계 방향으로 1.33바퀴 돌고 사라지고,
//  버튼이 원래 크기로 돌아와요. 4.04초마다 누를 때까지 반복해요.
//  버튼 위에 얹는 장식 층이라 버튼의 크기 · 색 · 글자 · 누르는 영역은 바뀌지 않아요.
//
//  웹 프로토타입의 border-sweep.js와 같은 값 · 같은 계산이에요. 값을 바꾸면 두 파일을 같이 바꿔 주세요.
//  iOS 17+
//

import SwiftUI

// MARK: - 값

public enum BorderSweepSpec {
    /// 한 주기 (초)
    public static let cycle: Double = 4.04
    /// 커지기: 0.63초부터 0.08초, decelerate
    public static let growStart: Double = 0.63
    public static let growDuration: Double = 0.08
    public static let peakScale: CGFloat = 1.025
    /// 빛줄기: 0.93초부터 1.6초 동안 1.33바퀴(한 바퀴 1.2초), linear
    public static let sweepStart: Double = 0.93
    public static let sweepDuration: Double = 1.6
    public static let laps: Double = 1.33
    /// 빛줄기 길이 (둘레 비율)
    public static let length: Double = 0.28
    /// 나타남 short1(0.15초) · 사라짐 medium1(0.3초)
    public static let fadeIn: Double = 0.15
    public static let fadeOut: Double = 0.30
    /// 원래대로: 2.89초부터 0.08초(커지기와 같은 속도), standard
    public static let backStart: Double = 2.89
    public static let backDuration: Double = 0.08
    /// 누름: 0.96, short1(0.15초) decelerate
    public static let pressedScale: CGFloat = 0.96
    public static let pressDuration: Double = 0.15

    public static let lineWidth: CGFloat = 2
    public static let glowWidth: CGFloat = 6
    public static let glowBlur: CGFloat = 3
    /// 꼬리로 갈수록 투명해지는 조각 수
    public static let segments = 12
    /// 빛 번짐이 잘리지 않게 버튼 밖으로 넓히는 여백
    public static let padding: CGFloat = 12
}

// MARK: - 이징 (모션 토큰)

struct UnitBezier {
    let x1, y1, x2, y2: Double

    static let decelerate = UnitBezier(x1: 0.2, y1: 0.8, x2: 0.2, y2: 1)
    static let standard = UnitBezier(x1: 0.65, y1: 0, x2: 0.35, y2: 1)

    func callAsFunction(_ x: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        let cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx
        let cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by
        var t = x
        for _ in 0..<8 {
            let fx = ((ax * t + bx) * t + cx) * t - x
            let d = (3 * ax * t + 2 * bx) * t + cx
            if abs(fx) < 1e-5 || d == 0 { break }
            t -= fx / d
        }
        return ((ay * t + by) * t + cy) * t
    }
}

// MARK: - 한 순간의 상태

public struct BorderSweepFrame: Equatable {
    public var scale: CGFloat = 1
    /// 빛줄기 머리 위치 (바퀴 수). nil이면 빛줄기 없음
    public var head: Double? = nil
    public var alpha: Double = 0

    public static let rest = BorderSweepFrame()

    /// 한 주기 안의 시각 t(초) → 상태
    public static func at(_ t: Double) -> BorderSweepFrame {
        typealias S = BorderSweepSpec
        var f = BorderSweepFrame()
        let growEnd = S.growStart + S.growDuration
        if t >= S.growStart && t < growEnd {
            f.scale = 1 + (S.peakScale - 1) * CGFloat(UnitBezier.decelerate((t - S.growStart) / S.growDuration))
        } else if t >= growEnd && t < S.backStart {
            f.scale = S.peakScale
        } else if t >= S.backStart && t < S.backStart + S.backDuration {
            f.scale = S.peakScale - (S.peakScale - 1) * CGFloat(UnitBezier.standard((t - S.backStart) / S.backDuration))
        }
        let s = t - S.sweepStart
        if s >= 0 && s <= S.sweepDuration {
            f.head = S.laps * s / S.sweepDuration
            let fadeOut = s > S.sweepDuration - S.fadeOut ? max(0, (S.sweepDuration - s) / S.fadeOut) : 1
            f.alpha = min(1, s / S.fadeIn) * fadeOut
        }
        return f
    }
}

// MARK: - 테두리 경로 (오른쪽 가운데에서 시계 방향)

/// cornerRadius가 nil이면 알약(Capsule).
public struct SweepBorder: Shape {
    public var cornerRadius: CGFloat?

    public init(cornerRadius: CGFloat? = nil) { self.cornerRadius = cornerRadius }

    public func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius ?? rect.height / 2, rect.height / 2, rect.width / 2)
        var p = Path()
        // SwiftUI 좌표(y 아래로)에서 clockwise: false가 화면상 시계 방향이에요.
        p.move(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

// MARK: - 빛줄기 그리기

struct BorderSweepCanvas: View {
    var frame: BorderSweepFrame
    var color: Color
    var cornerRadius: CGFloat?

    var body: some View {
        Canvas { context, size in
            guard let head = frame.head, frame.alpha > 0 else { return }
            let pad = BorderSweepSpec.padding
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: pad, dy: pad)
            let border = SweepBorder(cornerRadius: cornerRadius).path(in: rect)
            let n = BorderSweepSpec.segments
            let length = min(BorderSweepSpec.length, head)   // 시작할 때는 머리에서부터 자라나요
            let tip = head.truncatingRemainder(dividingBy: 1)

            func piece(from b: Double, to a: Double) -> Path {
                // b..a (바퀴 단위)를 0...1 경로 위 조각으로. 시작점을 지나면 두 조각으로 나눠요.
                var lo = b.truncatingRemainder(dividingBy: 1); if lo < 0 { lo += 1 }
                let hi = lo + (a - b)
                if hi <= 1 { return border.trimmedPath(from: lo, to: hi) }
                var p = border.trimmedPath(from: lo, to: 1)
                p.addPath(border.trimmedPath(from: 0, to: hi - 1))
                return p
            }
            func strokes(in ctx: inout GraphicsContext, width: CGFloat, opacity: Double) {
                for k in 0..<n {
                    let a = tip - length * Double(k) / Double(n)
                    let b = tip - length * Double(k + 1) / Double(n)
                    let op = pow(1 - Double(k) / Double(n), 1.6) * frame.alpha * opacity
                    ctx.stroke(piece(from: b, to: a + 0.002), with: .color(color.opacity(op)),
                               style: StrokeStyle(lineWidth: width, lineCap: k == 0 ? .round : .butt))
                }
            }
            // 빛 번짐: 같은 선을 6pt로 흐리게
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: BorderSweepSpec.glowBlur))
                strokes(in: &glow, width: BorderSweepSpec.glowWidth, opacity: 0.63)
            }
            strokes(in: &context, width: BorderSweepSpec.lineWidth, opacity: 1)
        }
        .padding(-BorderSweepSpec.padding)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Modifier

public struct BorderSweepModifier: ViewModifier {
    /// false면 빛줄기와 커지기를 멈추고 원래 크기로 둬요 (누르는 동안 · 화면이 가려졌을 때 등).
    var isActive: Bool
    var color: Color
    var cornerRadius: CGFloat?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    public func body(content: Content) -> some View {
        let running = isActive && !reduceMotion
        TimelineView(.animation(minimumInterval: nil, paused: !running)) { timeline in
            let f = running ? BorderSweepFrame.at(elapsed(timeline.date)) : .rest
            content
                .overlay { BorderSweepCanvas(frame: f, color: color, cornerRadius: cornerRadius) }
                .scaleEffect(f.scale)
        }
        .onAppear { start = .now }
        .onChange(of: running) { _, isRunning in if isRunning { start = .now } }   // 다시 켜지면 정지 구간부터
    }

    private func elapsed(_ date: Date) -> Double {
        let t = date.timeIntervalSince(start)
        return t.truncatingRemainder(dividingBy: BorderSweepSpec.cycle)
    }
}

public extension View {
    /// 미션 CTA 버튼 테두리 빛줄기 (E21 v2). cornerRadius nil = 알약.
    func borderSweep(isActive: Bool = true, color: Color = .white, cornerRadius: CGFloat? = nil) -> some View {
        modifier(BorderSweepModifier(isActive: isActive, color: color, cornerRadius: cornerRadius))
    }
}

// MARK: - 버튼 스타일 (Figma 값 그대로 + 빛줄기)

public struct MissionCTAButtonStyle: ButtonStyle {
    public enum Kind {
        /// HOME-02-001 '미션인증' · HOME-02-002 '미션하기': 노란 알약, Pretendard Bold 22/30
        case primary
        /// HOME-05-001 배너 '사진 찍기': 흰 바탕, 높이 36, 모서리 10, Pretendard Bold 14/19
        case bannerAction
    }

    var kind: Kind
    /// 강조(빛줄기)를 켤지. 화면 뒤로 가려졌을 때(예: 미루기 타이머 아래의 02-001 버튼)는 false로.
    var highlight: Bool

    public init(_ kind: Kind = .primary, highlight: Bool = true) {
        self.kind = kind
        self.highlight = highlight
    }

    public func makeBody(configuration: Configuration) -> some View {
        styled(configuration.label)
            // 누르는 순간 빛줄기를 멈추고, 떼면 정지 구간부터 다시 시작해요.
            .borderSweep(isActive: highlight && !configuration.isPressed,
                         color: .white,
                         cornerRadius: kind == .bannerAction ? 10 : nil)
            .scaleEffect(configuration.isPressed ? BorderSweepSpec.pressedScale : 1)
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: BorderSweepSpec.pressDuration), value: configuration.isPressed)
    }

    @ViewBuilder private func styled(_ label: Configuration.Label) -> some View {
        switch kind {
        case .primary:
            label
                .font(.custom("Pretendard-Bold", size: 22))
                .lineSpacing(8)
                .foregroundStyle(Color(red: 0x55 / 255, green: 0x4C / 255, blue: 0x0E / 255))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .padding(.horizontal, 32)
                .background(Capsule().fill(Color(red: 1, green: 0xED / 255, blue: 0x76 / 255)))
                .contentShape(Capsule())
        case .bannerAction:
            label
                .font(.custom("Pretendard-Bold", size: 14))
                .foregroundStyle(Color(red: 0x55 / 255, green: 0x4C / 255, blue: 0x0E / 255))
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .circular).fill(.white))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

// MARK: - Preview

private let skyGradient = LinearGradient(
    stops: [.init(color: Color(red: 0x81 / 255, green: 0xC7 / 255, blue: 0xF8 / 255), location: 0),
            .init(color: Color(red: 0x8E / 255, green: 0xD2 / 255, blue: 0xDA / 255), location: 0.75),
            .init(color: Color(red: 0xA2 / 255, green: 0xE1 / 255, blue: 0xAE / 255), location: 1.055)],
    startPoint: .top, endPoint: .bottom)

#Preview("미션인증 · HOME-02-001") {
    ZStack {
        skyGradient.ignoresSafeArea()
        Button("미션인증") {}
            .buttonStyle(MissionCTAButtonStyle(.primary))
            .padding(.horizontal, 24)
    }
}

#Preview("미션하기 · HOME-02-002") {
    ZStack {
        skyGradient.ignoresSafeArea()
        Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
        Color(red: 40 / 255, green: 40 / 255, blue: 40 / 255).opacity(0.65).ignoresSafeArea()
        Button("미션하기") {}
            .buttonStyle(MissionCTAButtonStyle(.primary))
            .padding(.horizontal, 24)
    }
}

#Preview("사진 찍기 · HOME-05-001 배너") {
    ZStack {
        Color(white: 0.96).ignoresSafeArea()
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                Text("09:50").font(.custom("Pretendard-Bold", size: 30)).monospacedDigit()
                Text("시간 안에 사진을 올리면\n오늘 미션 성공이에요").font(.system(size: 14))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("사진 찍기") {}
                .buttonStyle(MissionCTAButtonStyle(.bannerAction))
        }
        .padding(EdgeInsets(top: 20, leading: 16, bottom: 20, trailing: 20))
        .frame(height: 124)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(red: 245 / 255, green: 39 / 255, blue: 39 / 255).opacity(0.9)))
        .padding(.horizontal, 10)
    }
}

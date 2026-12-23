import SwiftUI

// 미션 성공 색종이 — 하루 흐름 v7 프로토타입의 confetti()를 그대로 옮긴 코드예요.
//
// 물리 시뮬레이션(CAEmitterLayer · 속도 · 중력)이 아니라
// 조각마다 정해진 경로를 키프레임(0 / 30% / 75% / 100%)으로 따라가요.
// 그래서 프로토타입과 같은 모양으로 터지고 떨어져요.
//
// 쓰는 곳: 미션 성공 팝업이 뜰 때 한 번 (팝업 꼬끼 등장과 같은 순간)
// 레이어: 딤(#282828 65%) 위 · 팝업 꼬끼 카드 아래
// 동작 줄이기: 생략
// iOS 17+ (UnitCurve.bezier)
//
//   ZStack {
//       Color(hex: 0x282828).opacity(0.65)          // 딤
//       ConfettiView(trigger: successCount)          // 색종이
//       SuccessPopup()                               // 팝업 꼬끼
//   }

struct ConfettiView: View {
    /// 터지는 점 (화면 좌표 pt). 프로토타입: x 201 · y 372 (= 팝업 top 252 + 120)
    var origin: CGPoint = CGPoint(x: 201, y: 372)
    /// 값이 바뀔 때마다 한 번 터져요
    var trigger: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pieces: [ConfettiPiece] = []
    @State private var start: Date?

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { timeline in
            Canvas { context, _ in
                guard let start else { return }
                let t = timeline.date.timeIntervalSince(start)
                for piece in pieces {
                    let f = piece.frame(at: t)
                    guard f.opacity > 0 else { continue }
                    var c = context
                    c.opacity = f.opacity
                    // CSS와 같은 순서: translate → rotate → scale, 기준점은 조각 가운데
                    c.translateBy(x: origin.x + f.x + piece.size.width / 2,
                                  y: origin.y + f.y + piece.size.height / 2)
                    c.rotate(by: .degrees(f.rotation))
                    c.scaleBy(x: f.scale, y: f.scale)
                    let rect = CGRect(x: -piece.size.width / 2, y: -piece.size.height / 2,
                                      width: piece.size.width, height: piece.size.height)
                    let path = piece.round ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: 2)
                    c.fill(path, with: .color(piece.color))
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { fire() }
    }

    private func fire() {
        guard !reduceMotion else { return }
        let burst = Date.now
        pieces = (0..<48).map(ConfettiPiece.make)
        start = burst
        // 가장 긴 조각이 1.5초 → 끝나면 정리
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            if start == burst { start = nil; pieces = [] }
        }
    }
}

struct ConfettiPiece {
    let size: CGSize
    let color: Color
    let round: Bool
    /// 30% 지점(가장 멀리 튄 곳)까지의 이동 pt
    let dx: CGFloat
    let dy: CGFloat
    /// 끝까지 도는 각도 (−360° ~ 360°)
    let rotation: Double
    /// 1.0 ~ 1.5초
    let duration: Double

    static let colors: [Color] = [0xFFE45C, 0xFFED76, 0x83C8F3, 0x9EE7F2, 0xF52828, 0xFF8A8B].map(Color.init(hex24:))

    /// 프로토타입 confetti()와 같은 범위의 랜덤 값
    static func make(_ i: Int) -> ConfettiPiece {
        let w = 8 + CGFloat.random(in: 0..<7)                     // 8 ~ 15pt
        let h = Bool.random() ? w : w * 0.45                      // 절반은 정사각 · 절반은 길쭉
        let angle = Double.random(in: 0..<(2 * .pi))              // 사방
        let speed = 90 + Double.random(in: 0..<120)               // 90 ~ 210pt
        return ConfettiPiece(
            size: CGSize(width: w, height: h),
            color: colors[i % colors.count],                      // 6색을 차례로
            round: Double.random(in: 0..<1) < 0.3,                // 30%는 동그라미
            dx: cos(angle) * speed,
            dy: sin(angle) * speed * 0.8 - 40,                    // 세로는 0.8배 · 40pt 위로
            rotation: (Double.random(in: 0..<1) - 0.5) * 720,
            duration: 1.0 + Double.random(in: 0..<0.5)
        )
    }

    struct Frame {
        var x: CGFloat, y: CGFloat, rotation: Double, scale: CGFloat, opacity: Double
        static func lerp(_ a: Frame, _ b: Frame, _ t: Double) -> Frame {
            Frame(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t,
                  rotation: a.rotation + (b.rotation - a.rotation) * t,
                  scale: a.scale + (b.scale - a.scale) * t,
                  opacity: a.opacity + (b.opacity - a.opacity) * t)
        }
    }

    // 구간별 이징 (프로토타입 keyframe easing 그대로)
    static let burst = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.1, y: 0.8), endControlPoint: UnitPoint(x: 0.3, y: 1))   // 0 → 30%: 빠르게 튀었다 멈춤
    static let drop = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.4, y: 0), endControlPoint: UnitPoint(x: 0.8, y: 0.6))    // 30 → 75%: 점점 빨리 떨어짐
                                                                                                                                   // 75 → 100%: linear

    /// t초 뒤의 위치 · 회전 · 크기 · 투명도
    func frame(at t: TimeInterval) -> Frame {
        let p = min(max(t / duration, 0), 1)
        let k0 = Frame(x: 0, y: 0, rotation: 0, scale: 0.4, opacity: 1)
        let k1 = Frame(x: dx, y: dy, rotation: rotation * 0.5, scale: 1, opacity: 1)
        let k2 = Frame(x: dx * 1.1, y: dy + 80, rotation: rotation * 0.8, scale: 0.95, opacity: 1)
        let k3 = Frame(x: dx * 1.15, y: dy + 120, rotation: rotation, scale: 0.9, opacity: 0)
        if p < 0.3 { return .lerp(k0, k1, Self.burst.value(at: p / 0.3)) }
        if p < 0.75 { return .lerp(k1, k2, Self.drop.value(at: (p - 0.3) / 0.45)) }
        return .lerp(k2, k3, (p - 0.75) / 0.25)
    }
}

private extension Color {
    init(hex24 v: Int) {
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

# 온보딩 · Lottie 원본 (v01)

개발에 전달했던 Lottie 버전 원본이에요. Rive로 합친 버전은 `../rive`에 있어요.

- `kkokki_background.json` — 화면 1 그라데이션 → #FFED76 (탭하면 한 번)
- `kkokki_character.json` — 마커 `intro`(0–264f, 한 번) → `idle_loop`(264–600f, 반복), 60fps, 402×874
- `KkokkiOnboardingView.swift` — 제목·말풍선(SwiftUI) + 위 두 Lottie를 쌓는 화면 코드 (lottie-ios 4.4+)

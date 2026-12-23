# kkokkio_motion

꼬끼오의 모션 자료예요. 앱에 들어가는 꼬끼(Rive)와 화면 모션(값 + SwiftUI 코드)이 있어요.

- **riv 파일의 원본은 이 저장소예요.** 구글 드라이브는 전달용 사본이에요.
- 정리 전 상태(상태별 꼬끼 폴더, day-flow v1~v6)는 커밋 `9deca94`에 있어요.

## rive/ · 앱에 들어가는 꼬끼

| 폴더 | 화면 | 앱용 파일 | 앱 안 이름 |
| --- | --- | --- | --- |
| [rive/kkokki](rive/kkokki/) | 홈 꼬끼 5가지 상태 (대기 · 깨우기 · 성공 · 알람 꺼짐 · 실패) | `dist/kk_kkokki_v04.riv` | `kk_kkokki_v04.riv` |
| [rive/mission-start](rive/mission-start/) | HOME-02-001 미션 시작 | `dist/kk_mission_start_v01.riv` | `wake-mission-start.riv` |
| [rive/onboarding](rive/onboarding/) | AUTH-02-001 → 002 온보딩 | `dist/kk_kkokki_onboarding_v02.riv` | 아직 앱에 없음. 앱은 Lottie(`lottie-v01/`)를 씀 (확인 필요) |

- 폴더마다 `dist/`에 앱용 `.riv`와 에디터용 `.rev`가 있어요. 나머지(`*.rml`, `*.luau`)는 riv를 만드는 소스예요.
- 입력값과 상태는 riv 파일 안이 기준이에요. 폴더 README는 설명이에요.

## ui/ · 화면 모션

| 폴더 | 내용 |
| --- | --- |
| [ui/day-flow](ui/day-flow/) | 하루 흐름 v7 (대기 → 인증 → 성공/실패 → 자정). [프로토타입](https://claude.ai/artifact/BWjqV85ut2kfgy6FooaUYM) · [모션 목록](https://claude.ai/artifact/VHMB7bCE9aNw25TYajg26N) · 색종이 SwiftUI 코드 |
| [ui/cta-border-sweep](ui/cta-border-sweep/) | 미션 버튼 빛줄기 (웹 · iOS 코드) |

## 예전 프로토타입 (아티팩트)

파일은 지웠고 아티팩트는 그대로 열려요.

| 화면 | 아티팩트 |
| --- | --- |
| 기상 대기 홈 (알람 켜짐) | https://claude.ai/artifact/V3bsBJGZtphxd8KjFjX6wp |
| 기상 대기 홈 (알람 꺼짐) | https://claude.ai/artifact/WZRazjimYLfEKF8zCcnLVZ |
| 기상 홈 (인증시간) | https://claude.ai/artifact/TyGqDA8RkwATKGehRigDMS |
| 인증 완료 홈 (성공) | https://claude.ai/artifact/4HD6kWVrsyX4KMv4gq5k5E |
| 인증 완료 홈 (실패) | https://claude.ai/artifact/CWVDiiDpehubSNk9pZSPGE |

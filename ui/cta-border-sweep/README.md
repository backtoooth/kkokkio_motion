# 미션 버튼 빛줄기 (E21 v2 · borderSweep)

미션 CTA 버튼을 누를 때까지 강조하는 모션이에요. 버튼이 살짝 커진 뒤 흰 빛줄기가 테두리를 따라 돌고 사라지고, 버튼이 원래 크기로 돌아와요. 4.04초마다 반복해요.

- 적용 버튼: HOME-02-001 ‘미션인증’ · HOME-02-002 ‘미션하기’ · HOME-05-001 배너 ‘사진 찍기’ (모두 흰 빛줄기)
- 버튼 위에 얹는 장식 층이라 버튼의 크기 · 색 · 글자 · 누르는 영역은 바뀌지 않아요.
- 시안: https://claude.ai/artifact/5ZgzorkBcFezeDKwFEK6wR · 하루 흐름 v5: https://claude.ai/artifact/CaSB3ESaQzLmrXU33sMGye (`day-flow/prototype-v5`) · 값 조절 슬라이더는 v4: https://claude.ai/artifact/TWzye4Bjc1HCvxrqUCE2FE
- 예전 E21(2.4초마다 부풀기 + 노란 고리)을 대신해요.

## 값

| 구간 | 시작 | 길이 | 값 | 이징 |
| --- | --- | --- | --- | --- |
| 정지 | 0 | 630ms | scale 1 | — |
| 커지기 | 630ms | 80ms | scale 1 → 1.025 | decelerate (.2,.8,.2,1) |
| 빛줄기 | 930ms | 1600ms | 오른쪽 가운데에서 시계 방향으로 1.33바퀴(한 바퀴 1.2초). 길이 둘레의 28%, 두께 2pt, 꼬리로 갈수록 투명(12조각, 투명도 (1 − k/12)^1.6). 빛 번짐: 같은 선 6pt · 흐림 3pt · 63% | linear |
| 빛줄기 나타남 · 사라짐 | 930ms · 2230ms | 150ms (`short1`) · 300ms (`medium1`) | 투명도 0 ↔ 1 | linear |
| 원래대로 | 2890ms | 80ms (커지기와 같은 속도) | scale 1.025 → 1 | standard (.65,0,.35,1) |
| 주기 | | 4040ms | 누를 때까지 반복 | |

- **누르기**: 누르는 순간 빛줄기를 끄고 scale 0.96 (150ms, decelerate). 떼면 정지 구간부터 다시 시작해요.
- **멈춤**: 버튼이 가려졌을 때(미루기 타이머 아래의 ‘미션인증’ 등)와 화면 전환 중에는 멈춰요.
- **동작 줄이기**: 효과 없이 버튼만 보여 줘요.
- 처음 값은 참고 영상(4.8초)을 프레임 단위로 재서 정했어요(커지기 220ms · 1.04배, 한 바퀴 1.5초, 원래대로 300ms). 하루 흐름 v4의 슬라이더로 직접 조정해 지금 값(1.025배 · 한 바퀴 1.2초 · 커지기/돌아오기 80ms)으로 바꿨어요. 쉬는 시간(처음 630ms, 다 커진 뒤 220ms, 빛줄기 뒤 360ms, 끝 1070ms)은 그대로예요.

## iOS (SwiftUI, iOS 17+)

`ios/BorderSweep.swift` 하나를 프로젝트에 넣으면 돼요.

```swift
// 02-001 · 02-002: 노란 알약 버튼
Button("미션인증") { startMission() }
    .buttonStyle(MissionCTAButtonStyle(.primary, highlight: !isSnoozeShown))

// 05-001 배너
Button("사진 찍기") { openCamera() }
    .buttonStyle(MissionCTAButtonStyle(.bannerAction))

// 다른 모양에 붙일 때 (cornerRadius nil = 알약)
myView.borderSweep(isActive: true, color: .white, cornerRadius: 12)
```

| 이름 | 하는 일 |
| --- | --- |
| `BorderSweepSpec` | 위 표의 값 |
| `BorderSweepFrame.at(t)` | 주기 안의 시각 → 크기 · 빛줄기 위치 · 투명도 |
| `SweepBorder` | 오른쪽 가운데에서 시계 방향으로 도는 테두리 경로 (알약 / 둥근 사각형) |
| `BorderSweepModifier` · `.borderSweep()` | `TimelineView(.animation)` + `Canvas`로 그려요. 꺼져 있거나 동작 줄이기면 타임라인을 멈춰요 |
| `MissionCTAButtonStyle` | Figma 버튼 모양 + 빛줄기 + 누름(0.96). `#Preview` 3개 |

- 빛줄기는 `Path.trimmedPath(from:to:)`로 테두리를 12조각 잘라 그려요. 시작점을 지나는 조각은 두 조각으로 나눠요.
- 빛줄기 층은 `allowsHitTesting(false)` · `accessibilityHidden(true)`라 VoiceOver와 터치에 영향이 없어요.
- 폰트는 앱에 들어 있는 `Pretendard-Bold`를 써요.
- 이 저장소에서는 리눅스 환경이라 Xcode로 빌드 · 미리보기를 확인하지 못했어요. 웹 버전과 같은 수식이라 시안 페이지와 같은 시각에 같은 모습이 나와야 해요. Xcode에서 `#Preview`로 한 번 확인해 주세요.

## 웹 프로토타입

`web/border-sweep.js` — 같은 값 · 같은 계산. `BorderSweep.attach(button, { color, radius })`로 버튼 안에 SVG 층을 붙이고, 매 프레임 `BorderSweep.frame(t)`의 `scale`을 버튼에, `head` · `alpha`를 `render()`에 넘겨요. 하루 흐름 v5가 이 파일을 그대로 넣어 써요.

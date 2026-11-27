# 기상 인증 완료 홈(성공) 마스코트 · 배경 모션

HOME-05-001 기상 인증 완료 홈(성공) 화면에서 꼬끼가 추는 축하 춤, 인터랙션, 뒤쪽 그라데이션이 천천히 움직이는 배경의 프로토타입과 구현 코드예요.

- 프로토타입(아티팩트): https://claude.ai/artifact/4HD6kWVrsyX4KMv4gq5k5E
- Figma 화면: [Kkokkio_01_Exploration · 1422:23605](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1422-23605)
- 캐릭터: [Mascot · 1806:7500](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1806-7500)

## 파일

| 경로 | 내용 |
| --- | --- |
| `prototype/index.html` | 화면 프로토타입, 인터랙션 목록, 모션 값 표, 코드 뷰 (브라우저로 바로 열기) |
| `src/success-mascot.js` | 캐릭터 엔진 `createSuccessMascot()` + 배경 `createGradientDrift()`, 값은 `SUCCESS_MASCOT_CONFIG` · `SUCCESS_BG_CONFIG` (의존성 없음, ES 모듈) |
| `src/success-mascot.svg` | 부위별 그룹(`data-part`)으로 나눈 캐릭터 SVG |

`src/` 파일은 `prototype/index.html` 안의 코드와 SVG를 그대로 뽑아 둔 거예요. 값을 바꿀 때는 둘을 같이 고쳐 주세요.

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 · 축하 춤 (1.6초 박자) | 좌우 ±4° 흔들며 가운데에서 2.2px 통통, 날개 번갈아 흔들기, 눈웃음 찡긋. 4박자(6.4초)마다 날개를 번쩍 들고 깡충 + 말풍선 들썩(`onCheer`) |
| 배경 그라데이션 (항상) | 위·아래 빛 덩어리가 이동 ±70~90px, 회전 ±35~45°, 크기 ±16~20%로 5.5~11초 주기를 서로 어긋나게 반복 |
| 커서·손가락 이동 | 감은 눈이 살짝 따라가고 몸이 최대 2.5° 기울어요 |
| 탭 | 점프 + 날개 퍼덕, 볼 빨개짐, 칭찬 대사 변경 (3.2초 뒤 복귀) |
| 길게 누르기 (0.45초+) | 웅크렸다가 높이 점프하며 공중에서 한 바퀴 빙글(scaleX), “빙글~ 신난다꼬!” |
| 연타 (1.4초 안 4번) | 비틀거리며 날개 허우적, “너무 기뻐서 어지럽다꼬” |

## 사용법

```js
import { createSuccessMascot, createGradientDrift } from './src/success-mascot.js';

const m = createSuccessMascot(svg, { onSay: (line) => renderBubble(line.a, line.b), onCheer: () => pulseBubble() });
const bg = createGradientDrift(document.querySelectorAll('[data-glow]'));   // data-glow="top|bottom", data-base="기본 transform"

button.addEventListener('pointerdown', () => m.pressStart());
button.addEventListener('pointerup', () => m.pressEnd());
window.addEventListener('pointermove', (e) => m.lookAt(e.clientX, e.clientY));
```

## 구현 메모

- 이전 화면과 같은 엔진 구조예요. 춤 박자의 위상으로 흔들기·통통·날개를 계산하고 스프링 4개(스쿼시, 볏, 육수, 팔)를 얹어요.
- 팔은 HOME-01-001처럼 몸 실루엣과 한 path라서, path는 그대로 두고 `clipPath`로 팔 부분만 잘라 따로 회전해요.
- 배경은 블러를 고정한 빛 덩어리 두 개의 transform(이동·회전·크기)만 바꿔요. SwiftUI에서는 블러 Ellipse 두 개에 같은 값을 TimelineView로 적용하거나 MeshGradient로 바꿔 구현할 수 있어요.
- 배경 빛의 위치·그라데이션 방향은 Figma 화면 색을 재서 맞춘 근사치예요(아래쪽 빛은 회전된 도형이라 좌표를 그대로 옮기면 맞지 않았어요).
- 동작 줄이기 설정을 켜면 춤과 배경 움직임이 멈추고 점프는 35%로 줄어요.

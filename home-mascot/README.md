# 기상 대기 홈 (알람 켜짐) 마스코트 모션

기상 대기 홈(HOME-01-001) 화면의 꼬끼오 캐릭터가 대기 모션을 하고 입력에 반응하는 프로토타입과 구현 코드예요.

- 프로토타입(아티팩트): https://claude.ai/artifact/V3bsBJGZtphxd8KjFjX6wp
- Figma 화면: [Kkokkio_01_Exploration · 1406:18474](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1406-18474)
- 캐릭터: [Mascot · 1806:7119](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1806-7119)

## 파일

| 경로 | 내용 |
| --- | --- |
| `prototype/index.html` | 홈 화면 프로토타입, 인터랙션 목록, 모션 값 표, 코드 뷰 (브라우저로 바로 열기) |
| `src/mascot.js` | 모션 엔진 `createMascot()`와 모든 값을 모은 `MASCOT_CONFIG` (의존성 없음, ES 모듈) |
| `src/mascot.svg` | 부위별 그룹(`data-part`)으로 나눈 캐릭터 SVG |
| `rive/` | 같은 캐릭터·인터랙션을 Rive로 옮긴 프로젝트(장면·Luau 엔진·앱용 `.riv`). 자세한 내용은 [rive/README.md](rive/README.md) |

`src/` 파일은 `prototype/index.html` 안의 코드와 SVG를 그대로 뽑아 둔 거예요. 값을 바꿀 때는 둘을 같이 고쳐 주세요.

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 | 숨쉬기, 좌우 흔들림, 볏·육수 2차 모션, 2~5초마다 깜빡임, 두리번 |
| 커서·손가락 이동 | 눈이 따라가고 몸이 최대 2.5° 기울어요 |
| 탭 | 팔을 붙이고 웅크림 → 점프하며 팔 78° 들기 → 내려오며 팔 내림 → 착지 스쿼시, 볼 빨개짐, 웃는 눈, 말풍선 대사 변경 |
| 길게 누르기 (0.45초+) | 웅크리고 눈 감음 → 떼면 높이 점프하며 "꼬끼오~!" |
| 연타 (1.4초 안 4번) | 비틀거리며 팔 허우적, 눈동자 빙글 |

## 사용법

```js
import { createMascot } from './src/mascot.js';

const svg = document.querySelector('#mascot svg');   // src/mascot.svg 마크업
const m = createMascot(svg, { onSay: (line) => renderBubble(line.a, line.b) });

button.addEventListener('pointerdown', () => m.pressStart());
button.addEventListener('pointerup', () => m.pressEnd());       // 짧으면 탭, 길면 큰 점프
button.addEventListener('pointercancel', () => m.cancelPress());
window.addEventListener('pointermove', (e) => m.lookAt(e.clientX, e.clientY));
```

API: `tap()` · `pressStart()` · `pressEnd()` · `cancelPress()` · `lookAt(x, y)` · `lookAway()` · `dizzy()` · `setSpeed(n)` · `setIdle(0~1)` · `destroy()`

## 구현 메모

- requestAnimationFrame 하나와 감쇠 스프링 4개(스쿼시, 볏, 육수, 팔)로 움직여요. 키프레임이 아니라서 탭이 연달아 들어와도 끊기지 않아요.
- 팔은 Figma에서 몸 실루엣과 한 path예요. path는 그대로 두고 `clipPath`로 팔 부분만 잘라 `arm-l`, `arm-r` 그룹에서 따로 회전시켜요. Figma에서 팔을 별도 레이어로 나눠 주면 더 크게 움직일 수 있어요.
- `eyes-happy`(^ ^)는 프로토타입에서 추가한 임시 그림이에요. 디자인이 확정되면 Figma 에셋으로 교체해 주세요.
- 시스템의 동작 줄이기 설정을 켜면 대기 모션은 멈추고 점프 높이는 35%로 줄어요.
- React Native는 react-native-svg `<G>` + Reanimated `useFrameCallback`, Flutter는 Ticker + Transform으로 같은 계산을 옮기면 돼요.
- 프로토타입은 Pretendard·OkDanDan 대신 Noto Sans KR·Jua로 보여요. 상단 배경 빛과 상태바는 근사치로 그렸어요.

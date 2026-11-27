# 기상 홈(인증시간) 마스코트 모션

HOME-05-001 기상 홈(인증시간) 화면에서 꼬끼가 부리를 크게 벌리고 날개를 퍼덕이며 사용자를 깨우는 동작과 인터랙션 프로토타입, 구현 코드예요.

- 프로토타입(아티팩트): https://claude.ai/artifact/TyGqDA8RkwATKGehRigDMS
- Figma 화면: [Kkokkio_01_Exploration · 1428:4030](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1428-4030)
- 캐릭터: Mascot · 1806:7457

## 파일

| 경로 | 내용 |
| --- | --- |
| `prototype/index.html` | 화면 프로토타입, 인터랙션 목록, 모션 값 표, 코드 뷰 (브라우저로 바로 열기) |
| `src/wake-mascot.js` | 모션 엔진 `createWakeMascot()`와 모든 값을 모은 `WAKE_MASCOT_CONFIG` (의존성 없음, ES 모듈) |
| `src/wake-mascot.svg` | 부위별 그룹(`data-part`)으로 나눈 캐릭터 SVG |

`src/` 파일은 `prototype/index.html` 안의 코드와 SVG를 그대로 뽑아 둔 거예요. 값을 바꿀 때는 둘을 같이 고쳐 주세요.

## 동작

| 트리거 | 반응 |
| --- | --- |
| 대기 (2.8초 주기) | 숨 들이마시며 몸·고개 들기 → “꼬끼오!” 외치기(부리 크게, 고개 좌우 ±4°, 날개 퍼덕, 볏·육수 출렁, 말풍선 들썩) → 발 번갈아 두 번 구르기. 외치는 중엔 깜빡이지 않음 |
| 커서·손가락 이동 | 눈이 따라가고 몸이 최대 2.5° 기울어요 |
| 탭 | 점프하며 날개 빠르게 퍼덕 + 한 번 더 외치기, 말풍선이 남은 시간으로 재촉 (`{left}`) |
| 길게 누르기 (0.45초+) | 웅크리고 날개 붙임 → 떼면 높이 점프하며 긴 외치기 “꼬끼오오오~!” |
| 연타 (1.4초 안 4번) | 비틀거리며 날개 허우적, 눈동자 빙글, “그래도 일어나라꼬!” |
| 사진 찍기 버튼 | 외치기를 잠깐 멈추고 날개를 번쩍 든 채 깡충 응원 |
| 배너 (Figma 모션) | translateY 0 → −6 → 0px, 2.4s ease-in-out 무한 |

## 사용법

```js
import { createWakeMascot } from './src/wake-mascot.js';

const m = createWakeMascot(svg, {
  onSay: (line) => renderBubble(line.a, line.b),   // a: 빨간 굵은 첫 줄, b: 둘째 줄
  onCrow: () => { /* 외치기 시작: 말풍선 들썩, 소리·햅틱 */ },
});
button.addEventListener('pointerdown', () => m.pressStart());
button.addEventListener('pointerup', () => m.pressEnd());
window.addEventListener('pointermove', (e) => m.lookAt(e.clientX, e.clientY));
photoButton.addEventListener('click', () => m.cheer());
```

API: `tap()` · `pressStart()` · `pressEnd()` · `cancelPress()` · `lookAt(x, y)` · `lookAway()` · `dizzy()` · `cheer()` · `setSpeed(n)` · `setIdle(0~1)` · `destroy()`

## 구현 메모

- HOME-01-001(`home-mascot`)과 같은 구조예요. rAF 하나에서 깨우기 주기의 위상(0~1)을 계산하고, 스프링 4개(스쿼시, 볏, 육수, 날개)를 얹어요.
- Figma Mascot(1806:7457)은 path 14개예요. 발·날개는 path 하나에 좌우가 같이 있어서 좌우 subpath만 나눴고, 부리 안 빨간 선은 볏 path에서 부리 그룹으로 옮겼어요. 모양 데이터는 바꾸지 않았어요.
- 10:00 타이머는 프로토타입용이라 실제 초 단위로 줄어들어요.
- 동작 줄이기 설정을 켜면 깨우기 루프와 배너 둥실이 멈추고 점프는 35%로 줄어요.
- 배경 분홍빛은 Figma의 블러 원 3개를 비슷하게 흉내 낸 거예요. 폰트는 Pretendard·OkDanDan 대신 Noto Sans KR·Jua로 보여요.

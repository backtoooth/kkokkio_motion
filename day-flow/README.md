# 하루 흐름 전환 프로토타입

대기 홈 → 인증시간 → 미션 안내 → 촬영 → 사진 확인 → 미션 성공 팝업 → 성공 홈 → 자정 → 다음 날 대기 홈까지, 지금까지 만든 화면을 하나로 이은 프로토타입이에요. 동물의 숲·치이카와 게임처럼 **바뀌는 원인에서 다음 화면이 자라나는** 방식으로 이었어요 (눌린 버튼이 커져 화면이 되고, 꼬끼가 날아가 다음 화면의 꼬끼가 되고, 배경 빛은 원인 좌표에서 원형으로 퍼져요).

- 프로토타입(아티팩트): https://claude.ai/artifact/HG1uWFnd56k7q2G4ssoKBu
- Figma: [대기 홈 1406:18474](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1406-18474) · [인증시간 1428:4030](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1428-4030) · [미션 안내 1892:10246](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1892-10246) · [카메라 1451:15583](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1451-15583) · [성공 팝업 1410:19779](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1410-19779) · [성공 홈 1422:23605](https://www.figma.com/design/9kwpeurG8JcSC8bsRQrHOp/Kkokkio_01_Exploration?node-id=1422-23605)

## 파일

| 경로 | 내용 |
| --- | --- |
| `prototype/index.html` | 전체 흐름. 세 캐릭터 엔진(`home-mascot`, `home-wake-mascot`, `home-success-mascot`의 `src/`와 같은 코드)과 OkDanDan 폰트가 들어 있어요. 브라우저로 바로 열면 돼요 |
| `prototype/*.svg, *.png, *.jpg` | Figma에서 내려받은 화면 요소 (미션 안내·카메라·팝업 그림, 아이콘, 예시 사진) |

## 전환

| 단계 | 계기 | 전환 |
| --- | --- | --- |
| 대기 → 인증시간 | 07:00 (‘알람 시각으로’ 버튼으로 건너뛰기) | 3·2·1분 카운트 → 꼬끼가 먼저 깨우는 자세로 바뀌고(웅크림 → 교체 → 튀어 오름) → 빨간 빛이 꼬끼에게서 원형으로 퍼짐 (1.1s) → 배너가 아래에서 튀어 올라옴 |
| 인증시간 → 미션 시작 | 배너 ‘사진 찍기’ | 꼬끼가 버튼 쪽으로 날개 번쩍 → 버튼이 커져 하늘색 화면이 됨 (0.62s) → 구석 꼬끼가 가운데로 날아와 큰 꼬끼가 됨 |
| 미션 시작 → 미션 안내 | 1.5초 뒤 자동 | 큰 꼬끼가 작아지며 양치 일러스트로 바뀜, 글자가 한 줄씩 올라옴, 3·2·1 카운트. X를 누르면 버튼 자리로 다시 줄어들어 인증시간 홈으로 |
| 미션 안내 → 촬영 | 카운트 0 | 일러스트 카드가 그대로 커져 카메라 화면이 됨, 남은 시간은 오른쪽 세로 막대로 |
| 촬영 → 사진 확인 | 셔터 | 플래시 → 화면이 줄어 사진 카드가 됨, 남은 시간은 위쪽 가로 막대로. ‘다시 찍기’는 반대로 |
| 사진 확인 → 성공 팝업 | ‘인증하기’ | 사진이 내 카드로 날아가 꽂힘, 타이머 멈춤 → 홈이 옅어지고 팝업 꼬끼가 튀어나오며 색종이 48개 (Figma 팝업 모션 값) |
| 성공 팝업 → 성공 홈 | ‘확인’ | 팝업 꼬끼가 작아지며 구석 제자리로 → 축하 자세로 교체 → 하늘색 빛이 내 카드에서 퍼짐 (1.3s), 배너는 내려감 |
| 성공 홈 → 다음 날 대기 홈 | 24:00 (‘자정으로’ 버튼으로 건너뛰기) | 그날은 계속 성공 홈 → 23:59에 밤하늘이 내려오고 꼬끼가 느려짐 → 0:00에 어둠 속에서 카드·배경·자세가 대기 홈으로 바뀌고 → 밤이 걷힘 |

`prefers-reduced-motion`이면 색종이와 큰 움직임을 줄여요.

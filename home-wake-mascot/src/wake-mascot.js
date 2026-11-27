/**
 * Kkokkio Wake Mascot (HOME-05-001 인증시간) — 깨우기 루프 + 인터랙션 엔진 (의존성 없음)
 * 사용법:
 *   const m = createWakeMascot(svgElement, { onSay: (line) => updateBubble(line), onCrow: () => pulseBubble() });
 *   button.onpointerdown = () => m.pressStart();
 *   button.onpointerup   = () => m.pressEnd();       // 짧으면 탭, 길면 큰 점프
 *   window.onpointermove = (e) => m.lookAt(e.clientX, e.clientY);
 *   photoButton.onclick  = () => m.cheer();
 * SVG에는 data-part="lift|body|foot-l|foot-r|arm-l|arm-r|head|face|eyes|eye-arc|brow|beak|wattle|comb|blush" 그룹이 있어야 해요.
 */
const WAKE_MASCOT_CONFIG = {
  pivots: { body: [36, 99], head: [36, 84], beak: [38.5, 55], wattle: [36.6, 72.4], comb: [34, 25],
            armL: [23, 83.5], armR: [49, 83.5], footL: [28, 97], footR: [44, 97], eyeY: 52.4, eyeCenter: [36, 52.4] },
  // 깨우기 주기: 들이마심 → 외치기 → 발 구르기 (위상 0~1)
  crow:   { period: 2.8, inhale: [0, 0.28], shout: [0.25, 0.68], stretch: 0.045, squash: 0.03, headLift: 1.5,
            shakeDeg: 4, shakeHz: 7, beakOpen: 0.1, beakInhale: 0.06, beakFlutterHz: 12,
            armRaise: 14, armFlap: 18, armFlapHz: 6, browLift: 1.8 },
  stomp:  { at: [0.72, 0.84], length: 0.1, lift: 2.5, tilt: 1.5 },
  sway:   { period: 5.6, deg: 1 },
  lean:   { deg: 2.5, range: 250, smooth: 6 },
  comb:   { stiffness: 160, damping: 7, follow: 0.9, kickShout: 120, kickTakeoff: 140, kickLand: -180 },
  wattle: { stiffness: 55, damping: 2.6, kickShout: 160, kickTakeoff: -160, kickLand: 220 },
  arm:    { stiffness: 260, damping: 13, up: 30, tuck: -12, land: -200, cheer: 38 },
  flap:   { duration: 0.6, hz: 10, deg: 26, longDuration: 1.1 },
  squash: { stiffness: 420, damping: 16, land: -2.4 },
  hop:    { velocity: 230, big: 300, gravity: 1500, anticipation: 0.09, anticipationKick: -1.8, stretch: 0.07 },
  blink:  { min: 2.2, max: 5.0, duration: 0.14, doubleChance: 0.25 },
  gaze:   { max: 1.6, range: 140, smooth: 16, idleAfter: 2.5, glanceMin: 1.6, glanceMax: 4 },
  press:  { hold: 0.45, crouch: 0.1 },
  dizzy:  { taps: 4, window: 1.4, duration: 1.1, deg: 8, hz: 6, flail: 28 },
  react:  { blushDecay: 1.2, cheer: 1.2, pauseAfterCheer: 1.6 },
  reducedMotion: { idle: 0, hopScale: 0.35 },
  lines: {   // a = 빨간 굵은 첫 줄, b = 둘째 줄. {left}는 남은 인증 시간으로 바뀌어요
    idle:  { a: '얼른 일어나라꼬!', b: '미션 시간이야' },
    tap: [
      { a: '{left} 남았다꼬!', b: '얼른 사진 찍으라꼬' },
      { a: '꼬끼오!', b: '눈 좀 떠 보라꼬' },
      { a: '아직 누워 있냐꼬?', b: '이불 밖으로 나오라꼬' },
    ],
    long:  { a: '꼬끼오오오~!', b: '이래도 안 일어나냐꼬?' },
    dizzy: { a: '어지럽다꼬…', b: '그래도 일어나라꼬!' },
    cheer: { a: '좋아, 찰칵!', b: '오늘 미션 성공하자꼬' },
  },
};

function createWakeMascot(svg, { onSay = () => {}, onCrow = () => {}, config = WAKE_MASCOT_CONFIG } = {}) {
  const C = config, P = C.pivots, TAU = Math.PI * 2;
  const q = (n) => svg.querySelector(`[data-part="${n}"]`);
  const el = { lift: q('lift'), body: q('body'), footL: q('foot-l'), footR: q('foot-r'), armL: q('arm-l'), armR: q('arm-r'),
               head: q('head'), face: q('face'), eyes: q('eyes'), eyeArc: q('eye-arc'), brow: q('brow'),
               beak: q('beak'), wattle: q('wattle'), comb: q('comb'), blush: q('blush') };
  const rand = (a, b) => a + Math.random() * (b - a);
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const bump = (x, [a, b]) => (x > a && x < b ? Math.sin((Math.PI * (x - a)) / (b - a)) : 0);   // 구간 안에서 0→1→0
  const reduce = window.matchMedia?.('(prefers-reduced-motion: reduce)');

  const s = {
    t: 0, speed: 1, idle: 1, cycleT: 0, lastPh: 0, pause: 0,
    y: 0, vy: 0, air: false, jumpIn: -1, jumpV: 0,
    sq: 0, vsq: 0, comb: 0, vComb: 0, wat: 0, vWat: 0, arm: 0, vArm: 0,
    lean: 0, gx: 0, gy: 0, glanceIn: 2, glance: [0, 0],
    blinkIn: rand(C.blink.min, C.blink.max), blinkT: -1,
    flap: 0, flapLen: 0, burst: 0, cheer: 0, blush: 0, dizzy: 0,
    pointer: null, pointerAt: -99, pressing: false, pressAt: 0, crouched: false, taps: [], lineIdx: -1,
  };

  function spring(x, v, target, k, d, dt) {
    const h = dt / 2;
    for (let i = 0; i < 2; i++) { v += (-k * (x - target) - d * v) * h; x += v * h; }
    return [x, v];
  }
  const say = (line) => onSay(line);

  function hop(v) {
    if (s.air || s.jumpIn >= 0) { s.vComb += 60; s.vWat += 80; s.flap = Math.max(s.flap, 0.3); return; }
    s.vsq += C.hop.anticipationKick;
    s.jumpIn = C.hop.anticipation;
    s.jumpV = v * (reduce?.matches ? C.reducedMotion.hopScale : 1);
  }
  function flap(len) { s.flap = s.flapLen = len; }
  function shout(len) { s.burst = len; s.vComb += C.comb.kickShout; s.vWat += C.wattle.kickShout; onCrow(); }

  function dizzy() {
    s.dizzy = C.dizzy.duration; s.cheer = 0; s.vWat += 200; s.vComb += 150;
    say(C.lines.dizzy);
  }
  function tap() {
    s.taps = s.taps.filter((x) => s.t - x < C.dizzy.window);
    s.taps.push(s.t);
    if (s.taps.length >= C.dizzy.taps) { s.taps = []; dizzy(); return; }
    hop(C.hop.velocity); flap(C.flap.duration); shout(0.5); s.blush = 1;
    s.lineIdx = (s.lineIdx + 1) % C.lines.tap.length;
    say(C.lines.tap[s.lineIdx]);
  }
  function cheer() {   // 사진 찍기
    s.cheer = C.react.cheer; s.pause = C.react.pauseAfterCheer; s.blush = 1;
    hop(C.hop.velocity); say(C.lines.cheer);
  }
  function pressStart() { s.pressing = true; s.pressAt = s.t; }
  function pressEnd() {
    if (!s.pressing) return;
    s.pressing = false;
    if (s.crouched) {
      s.crouched = false; s.blush = 1;
      hop(C.hop.big); flap(C.flap.longDuration); shout(1.1); say(C.lines.long);
    } else tap();
  }
  function cancelPress() { s.pressing = false; s.crouched = false; }
  function lookAt(x, y) { s.pointer = [x, y]; s.pointerAt = s.t; }
  function lookAway() { s.pointer = null; }

  function frame(rawDt) {
    const dt = Math.min(rawDt, 1 / 30) * s.speed;
    s.t += dt;
    const t = s.t;
    const A = reduce?.matches ? C.reducedMotion.idle : s.idle;
    if (s.pressing && !s.crouched && t - s.pressAt > C.press.hold) { s.crouched = true; s.blush = 1; }

    // ── 깨우기 주기 (응원·웅크림·어지러움 중엔 쉼)
    s.pause = Math.max(0, s.pause - dt);
    const loopOn = A > 0 && s.pause <= 0 && !s.crouched && s.dizzy <= 0;
    if (loopOn) s.cycleT += dt;
    const ph = (s.cycleT % C.crow.period) / C.crow.period;
    if (loopOn && s.lastPh < C.crow.shout[0] && ph >= C.crow.shout[0]) { s.vComb += C.comb.kickShout; s.vWat += C.wattle.kickShout; onCrow(); }
    s.lastPh = ph;
    const L = loopOn ? A : 0;
    s.burst = Math.max(0, s.burst - dt);
    const inhale = bump(ph, C.crow.inhale) * L;
    const shoutEnv = Math.max(bump(ph, C.crow.shout) * L, s.burst > 0 ? Math.min(1, s.burst * 4) : 0);
    const stompL = bump(ph, [C.stomp.at[0], C.stomp.at[0] + C.stomp.length]) * L;
    const stompR = bump(ph, [C.stomp.at[1], C.stomp.at[1] + C.stomp.length]) * L;

    // 포인터
    const box = svg.getBoundingClientRect();
    const ex = box.left + (P.eyeCenter[0] / 72) * box.width, ey = box.top + (P.eyeCenter[1] / 110) * box.height;
    const live = s.pointer && t - s.pointerAt < C.gaze.idleAfter;
    let dx = 0, dy = 0;
    if (live) { dx = s.pointer[0] - ex; dy = s.pointer[1] - ey; }

    // 몸 회전: 흔들림 + 기울기 + 발 구를 때 기우뚱 + 어지러움
    const leanTarget = live ? clamp(dx / C.lean.range, -1, 1) * C.lean.deg : 0;
    s.lean += (leanTarget - s.lean) * Math.min(1, dt * C.lean.smooth);
    let shake = 0;
    if (s.dizzy > 0) {
      s.dizzy -= dt;
      shake = Math.sin(t * TAU * C.dizzy.hz) * C.dizzy.deg * Math.sin(Math.PI * clamp(s.dizzy / C.dizzy.duration, 0, 1));
    }
    const rot = Math.sin((t * TAU) / C.sway.period) * C.sway.deg * A + s.lean + shake + (stompR - stompL) * C.stomp.tilt;

    // 고개: 들이마실 때 들고, 외칠 때 좌우로 흔듦
    const headRot = shoutEnv * Math.sin(t * TAU * C.crow.shakeHz) * C.crow.shakeDeg;
    const headY = -inhale * C.crow.headLift + shoutEnv * 0.8;

    // 점프
    if (s.jumpIn >= 0) {
      s.jumpIn -= dt;
      if (s.jumpIn < 0) { s.vy = -s.jumpV; s.air = true; s.vComb += C.comb.kickTakeoff; s.vWat += C.wattle.kickTakeoff; }
    }
    if (s.air) {
      s.vy += C.hop.gravity * dt; s.y += s.vy * dt;
      if (s.y >= 0) { s.y = 0; s.vy = 0; s.air = false; s.vsq += C.squash.land; s.vComb += C.comb.kickLand; s.vWat += C.wattle.kickLand; s.vArm += C.arm.land; }
    }

    // 스쿼시
    [s.sq, s.vsq] = spring(s.sq, s.vsq, s.crouched ? -C.press.crouch : 0, C.squash.stiffness, C.squash.damping, dt);
    const stretch = s.air ? clamp(-s.vy / C.hop.velocity, -1, 1) * C.hop.stretch : 0;
    const sy = 1 + inhale * C.crow.stretch - shoutEnv * C.crow.squash + s.sq + stretch;
    const sx = 1 - inhale * C.crow.stretch * 0.6 + shoutEnv * C.crow.squash * 0.6 - s.sq * 0.6 - stretch * 0.5;

    // 볏·육수
    [s.comb, s.vComb] = spring(s.comb, s.vComb, -(rot + headRot) * C.comb.follow, C.comb.stiffness, C.comb.damping, dt);
    [s.wat, s.vWat] = spring(s.wat, s.vWat, -(rot + headRot), C.wattle.stiffness, C.wattle.damping, dt);

    // 날개: 스프링(점프·웅크림·응원) + 외칠 때 퍼덕 + 탭 퍼덕
    s.cheer = Math.max(0, s.cheer - dt);
    let armTarget = 0;
    if (s.jumpIn >= 0 || s.crouched) armTarget = C.arm.tuck;
    if (s.air) armTarget = C.arm.up;
    if (s.cheer > 0) armTarget = C.arm.cheer;
    [s.arm, s.vArm] = spring(s.arm, s.vArm, armTarget, C.arm.stiffness, C.arm.damping, dt);
    s.flap = Math.max(0, s.flap - dt);
    const flapEnv = s.flap > 0 ? Math.sin(Math.PI * (s.flap / s.flapLen)) : 0;
    let arm = s.arm
      + inhale * C.crow.armRaise
      + shoutEnv * (C.crow.armRaise + C.crow.armFlap * Math.sin(t * TAU * C.crow.armFlapHz)) * (s.cheer > 0 ? 0 : 1)
      + flapEnv * C.flap.deg * Math.sin(t * TAU * C.flap.hz);
    if (s.dizzy > 0) arm += Math.sin(t * TAU * C.dizzy.hz * 1.3) * C.dizzy.flail * Math.sin(Math.PI * clamp(s.dizzy / C.dizzy.duration, 0, 1));

    // 부리: 들이마실 때 오므리고, 외칠 때 크게 + 떨림
    const beakS = 1 - inhale * C.crow.beakInhale + shoutEnv * (C.crow.beakOpen + 0.03 * Math.sin(t * TAU * C.crow.beakFlutterHz));

    // 깜빡임
    let lid = 1;
    if (s.blinkT >= 0) {
      s.blinkT += dt;
      const p = s.blinkT / C.blink.duration;
      if (p >= 1) { s.blinkT = -1; s.blinkIn = Math.random() < C.blink.doubleChance ? 0.12 : rand(C.blink.min, C.blink.max); }
      else lid = 1 - 0.92 * Math.sin(Math.PI * p);
    } else if ((s.blinkIn -= dt) <= 0 && shoutEnv < 0.2) s.blinkT = 0;   // 외치는 중엔 눈을 부릅뜸

    // 시선
    let gt;
    if (s.dizzy > 0) gt = [Math.cos(t * 14) * C.gaze.max, Math.sin(t * 14) * C.gaze.max * 0.8];
    else if (live) {
      const d = Math.hypot(dx, dy) || 1, m = Math.min(1, d / C.gaze.range) * C.gaze.max;
      gt = [(dx / d) * m, (dy / d) * m * 0.7];
    } else {
      if ((s.glanceIn -= dt) <= 0) {
        const r = Math.random();
        s.glance = r < 0.4 ? [0, 0] : r < 0.7 ? [-C.gaze.max * 0.9, -0.5] : [rand(-1, 1) * C.gaze.max, rand(-0.6, 0.8)];
        s.glanceIn = rand(C.gaze.glanceMin, C.gaze.glanceMax);
      }
      gt = s.glance;
    }
    s.gx += (gt[0] - s.gx) * Math.min(1, dt * C.gaze.smooth);
    s.gy += (gt[1] - s.gy) * Math.min(1, dt * C.gaze.smooth);
    s.blush = Math.max(0, s.blush - dt * C.react.blushDecay);

    // 적용
    const f = (n) => n.toFixed(3);
    const [bx, by] = P.body, [hx, hy] = P.head, [kx, ky] = P.beak;
    el.lift.setAttribute('transform', `translate(0 ${f(s.y)})`);
    el.body.setAttribute('transform', `translate(${bx} ${by}) rotate(${f(rot)}) scale(${f(sx)} ${f(sy)}) translate(${-bx} ${-by})`);
    const headT = `translate(0 ${f(headY)}) rotate(${f(headRot)} ${hx} ${hy})`;
    el.head.setAttribute('transform', headT);
    el.face.setAttribute('transform', headT);
    el.armL.setAttribute('transform', `rotate(${f(arm)} ${P.armL[0]} ${P.armL[1]})`);
    el.armR.setAttribute('transform', `rotate(${f(-arm)} ${P.armR[0]} ${P.armR[1]})`);
    el.footL.setAttribute('transform', `translate(0 ${f(-stompL * C.stomp.lift + (s.air ? -1.2 : 0))}) rotate(${f(-stompL * 8)} ${P.footL[0]} ${P.footL[1]})`);
    el.footR.setAttribute('transform', `translate(0 ${f(-stompR * C.stomp.lift + (s.air ? -1.2 : 0))}) rotate(${f(stompR * 8)} ${P.footR[0]} ${P.footR[1]})`);
    el.beak.setAttribute('transform', `translate(${kx} ${ky}) scale(${f(1 + (beakS - 1) * 0.4)} ${f(beakS)}) translate(${-kx} ${-ky})`);
    el.wattle.setAttribute('transform', `rotate(${f(s.wat)} ${P.wattle[0]} ${P.wattle[1]})`);
    el.comb.setAttribute('transform', `rotate(${f(s.comb)} ${P.comb[0]} ${P.comb[1]})`);
    el.brow.setAttribute('transform', `translate(0 ${f(-(inhale * 0.6 + shoutEnv) * C.crow.browLift)})`);
    const eyeT = `translate(${f(s.gx)} ${f(s.gy)}) translate(0 ${P.eyeY}) scale(1 ${f(lid)}) translate(0 ${-P.eyeY})`;
    el.eyes.setAttribute('transform', eyeT);
    el.eyeArc.setAttribute('transform', eyeT);
    el.blush.setAttribute('opacity', f(0.5 + 0.5 * Math.max(s.blush, shoutEnv * 0.6)));
  }

  let raf = 0, last = 0;
  function loop(now) { frame(last ? (now - last) / 1000 : 0); last = now; raf = requestAnimationFrame(loop); }
  raf = requestAnimationFrame(loop);
  document.addEventListener('visibilitychange', () => { last = 0; });

  return {
    tap, pressStart, pressEnd, cancelPress, lookAt, lookAway, dizzy, cheer,
    setSpeed: (v) => { s.speed = v; },
    setIdle: (v) => { s.idle = v; },
    destroy: () => cancelAnimationFrame(raf),
  };
}

export { WAKE_MASCOT_CONFIG, createWakeMascot };

/**
 * Kkokkio Success Mascot (HOME-05-001 인증 완료·성공) — 축하 춤 + 인터랙션 엔진, 배경 그라데이션 드리프트 (의존성 없음)
 * 사용법:
 *   const m = createSuccessMascot(svgElement, { onSay: (line) => updateBubble(line), onCheer: () => pulseBubble() });
 *   const bg = createGradientDrift(document.querySelectorAll('[data-glow]'));
 *   button.onpointerdown = () => m.pressStart();  button.onpointerup = () => m.pressEnd();
 *   window.onpointermove = (e) => m.lookAt(e.clientX, e.clientY);
 * SVG에는 data-part="lift|body|arm-l|arm-r|comb|blush|blush-l|brow|wattle|eyes|beak|feet" 그룹이 있어야 해요.
 */
const SUCCESS_MASCOT_CONFIG = {
  pivots: { body: [36, 99], comb: [34, 24.5], wattle: [29.2, 67.9], beak: [27.5, 62], eyeY: 52, eyeCenter: [29, 52],
            armL: [17.5, 82.5], armR: [54, 83], spinX: 36 },
  dance:  { period: 1.6, swayDeg: 4, bounce: 2.2, squash: 0.035, armBase: 8, armWave: 12, squint: 0.15, cheerEvery: 4 },
  lean:   { deg: 2.5, range: 250, smooth: 6 },
  comb:   { stiffness: 160, damping: 7, follow: 0.9, kickTakeoff: 140, kickLand: -180 },
  wattle: { stiffness: 55, damping: 2.6, kickTakeoff: -160, kickLand: 220 },
  arm:    { stiffness: 260, damping: 13, up: 70, tuck: -8, land: -260, cheer: 55 },
  flap:   { duration: 0.6, hz: 9, deg: 20 },
  squash: { stiffness: 420, damping: 16, land: -2.4 },
  hop:    { velocity: 230, cheer: 170, big: 320, gravity: 1500, anticipation: 0.09, anticipationKick: -1.8, stretch: 0.07 },
  spin:   { turns: 1 },
  gaze:   { max: 1.2, range: 140, smooth: 12 },
  press:  { hold: 0.45, crouch: 0.1 },
  dizzy:  { taps: 4, window: 1.4, duration: 1.1, deg: 8, hz: 6, flail: 28 },
  react:  { blushDecay: 1.2, talk: 0.6 },
  reducedMotion: { idle: 0, hopScale: 0.35 },
  lines: {   // a = 굵은 첫 줄, b = 둘째 줄
    idle:  { a: '5일 연속 성공!', b: '정말 대단하다꼬!' },
    tap: [
      { a: '최고라꼬!', b: '내일도 같이 일어나자꼬' },
      { a: '6일째도', b: '가보자꼬!' },
      { a: '오늘 하루도', b: '힘내라꼬!' },
    ],
    long:  { a: '빙글~', b: '신난다꼬!' },
    dizzy: { a: '으어어', b: '너무 기뻐서 어지럽다꼬' },
  },
};

// 배경 그라데이션 빛 덩어리: 이동(px)·회전(°)·크기(비율)를 서로 다른 주기(s)로 사인 반복
const SUCCESS_BG_CONFIG = {
  top:    { drift: [70, 45], driftPeriod: [7, 8.5], rotate: 45, rotatePeriod: 9, scale: 0.2, scalePeriod: 5.5, phase: 0 },
  bottom: { drift: [90, 60], driftPeriod: [8.5, 10.5], rotate: 35, rotatePeriod: 11, scale: 0.16, scalePeriod: 6.5, phase: 2.1 },
};

function createSuccessMascot(svg, { onSay = () => {}, onCheer = () => {}, config = SUCCESS_MASCOT_CONFIG } = {}) {
  const C = config, P = C.pivots, TAU = Math.PI * 2;
  const q = (n) => svg.querySelector(`[data-part="${n}"]`);
  const el = { lift: q('lift'), body: q('body'), armL: q('arm-l'), armR: q('arm-r'), comb: q('comb'), blush: q('blush'),
               blushL: q('blush-l'), brow: q('brow'), wattle: q('wattle'), eyes: q('eyes'), beak: q('beak'), feet: q('feet') };
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const reduce = window.matchMedia?.('(prefers-reduced-motion: reduce)');

  const s = {
    t: 0, speed: 1, idle: 1, danceT: 0, beat: 0,
    y: 0, vy: 0, air: false, jumpIn: -1, jumpV: 0,
    sq: 0, vsq: 0, comb: 0, vComb: 0, wat: 0, vWat: 0, arm: 0, vArm: 0, armHold: 0,
    lean: 0, gx: 0, gy: 0, flap: 0, spin: 0, spinLen: 0, blush: 0, talk: 0, dizzy: 0,
    pointer: null, pointerAt: -99, pressing: false, pressAt: 0, crouched: false, taps: [], lineIdx: -1,
  };

  function spring(x, v, target, k, d, dt) {
    const h = dt / 2;
    for (let i = 0; i < 2; i++) { v += (-k * (x - target) - d * v) * h; x += v * h; }
    return [x, v];
  }
  const say = (line) => { s.talk = C.react.talk; onSay(line); };

  function hop(v) {
    if (s.air || s.jumpIn >= 0) { s.vComb += 60; s.vWat += 80; s.flap = C.flap.duration; return false; }
    s.vsq += C.hop.anticipationKick;
    s.jumpIn = C.hop.anticipation;
    s.jumpV = v * (reduce?.matches ? C.reducedMotion.hopScale : 1);
    return true;
  }
  function cheerHop() { if (hop(C.hop.cheer)) { s.armHold = 0.5; s.talk = C.react.talk; onCheer(); } }
  function dizzy() { s.dizzy = C.dizzy.duration; s.vWat += 200; s.vComb += 150; say(C.lines.dizzy); }
  function tap() {
    s.taps = s.taps.filter((x) => s.t - x < C.dizzy.window);
    s.taps.push(s.t);
    if (s.taps.length >= C.dizzy.taps) { s.taps = []; dizzy(); return; }
    hop(C.hop.velocity); s.flap = C.flap.duration; s.blush = 1;
    s.lineIdx = (s.lineIdx + 1) % C.lines.tap.length;
    say(C.lines.tap[s.lineIdx]);
  }
  function pressStart() { s.pressing = true; s.pressAt = s.t; }
  function pressEnd() {
    if (!s.pressing) return;
    s.pressing = false;
    if (s.crouched) {
      s.crouched = false; s.blush = 1;
      if (hop(C.hop.big)) { s.spinLen = 2 * C.hop.big / C.hop.gravity + C.hop.anticipation; s.spin = s.spinLen; }
      s.armHold = 0.8; say(C.lines.long);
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

    // ── 축하 춤 (웅크림·어지러움 중엔 쉼)
    const danceOn = A > 0 && !s.crouched && s.dizzy <= 0;
    if (danceOn) s.danceT += dt;
    const L = danceOn ? A : 0;
    const ph = (s.danceT * TAU) / C.dance.period;
    const beat = Math.floor(s.danceT / C.dance.period);
    if (danceOn && beat !== s.beat) { s.beat = beat; if (beat % C.dance.cheerEvery === 0) cheerHop(); }
    const sw = Math.sin(ph), up = Math.abs(Math.cos(ph));        // up = 가운데 지날 때 1
    const danceY = -up * C.dance.bounce * L;
    const danceSq = (1 - up) * C.dance.squash * L;                 // 양 끝에서 살짝 눌림

    // 포인터
    const box = svg.getBoundingClientRect();
    const ex = box.left + (P.eyeCenter[0] / 72) * box.width, ey = box.top + (P.eyeCenter[1] / 110) * box.height;
    const live = s.pointer && t - s.pointerAt < 2.5;
    let dx = 0, dy = 0;
    if (live) { dx = s.pointer[0] - ex; dy = s.pointer[1] - ey; }
    const leanTarget = live ? clamp(dx / C.lean.range, -1, 1) * C.lean.deg : 0;
    s.lean += (leanTarget - s.lean) * Math.min(1, dt * C.lean.smooth);

    let shake = 0;
    if (s.dizzy > 0) {
      s.dizzy -= dt;
      shake = Math.sin(t * TAU * C.dizzy.hz) * C.dizzy.deg * Math.sin(Math.PI * clamp(s.dizzy / C.dizzy.duration, 0, 1));
    }
    const rot = sw * C.dance.swayDeg * L + s.lean + shake;

    // 점프
    if (s.jumpIn >= 0) {
      s.jumpIn -= dt;
      if (s.jumpIn < 0) { s.vy = -s.jumpV; s.air = true; s.vComb += C.comb.kickTakeoff; s.vWat += C.wattle.kickTakeoff; }
    }
    if (s.air) {
      s.vy += C.hop.gravity * dt; s.y += s.vy * dt;
      if (s.y >= 0) { s.y = 0; s.vy = 0; s.air = false; s.vsq += C.squash.land; s.vComb += C.comb.kickLand; s.vWat += C.wattle.kickLand; s.vArm += C.arm.land; }
    }
    [s.sq, s.vsq] = spring(s.sq, s.vsq, s.crouched ? -C.press.crouch : 0, C.squash.stiffness, C.squash.damping, dt);
    const stretch = s.air ? clamp(-s.vy / C.hop.velocity, -1, 1) * C.hop.stretch : 0;
    const sy = 1 - danceSq + s.sq + stretch;
    const sx = 1 + danceSq * 0.6 - s.sq * 0.6 - stretch * 0.5;

    // 볏·육수
    [s.comb, s.vComb] = spring(s.comb, s.vComb, -rot * C.comb.follow, C.comb.stiffness, C.comb.damping, dt);
    [s.wat, s.vWat] = spring(s.wat, s.vWat, -rot, C.wattle.stiffness, C.wattle.damping, dt);

    // 팔: 점프 중엔 번쩍, 깡충 응원 땐 잠깐 유지, 웅크림엔 붙임 + 춤 박자에 번갈아 흔들기
    s.armHold = Math.max(0, s.armHold - dt);
    let armTarget = 0;
    if (s.jumpIn >= 0 || s.crouched) armTarget = C.arm.tuck;
    if (s.air) armTarget = C.arm.up;
    else if (s.armHold > 0) armTarget = C.arm.cheer;
    [s.arm, s.vArm] = spring(s.arm, s.vArm, armTarget, C.arm.stiffness, C.arm.damping, dt);
    s.flap = Math.max(0, s.flap - dt);
    const flap = s.flap > 0 ? Math.sin(Math.PI * (s.flap / C.flap.duration)) * C.flap.deg * Math.sin(t * TAU * C.flap.hz) : 0;
    let flail = 0;
    if (s.dizzy > 0) flail = Math.sin(t * TAU * C.dizzy.hz * 1.3) * C.dizzy.flail * Math.sin(Math.PI * clamp(s.dizzy / C.dizzy.duration, 0, 1));
    const armL = s.arm + (C.dance.armBase + C.dance.armWave * sw) * L + flap + flail;
    const armR = s.arm + (C.dance.armBase - C.dance.armWave * sw) * L + flap - flail;

    // 빙글 (길게 누르기): 공중에 있는 동안 scaleX 1 → −1 → 1
    let spinX = 1;
    if (s.spin > 0) { s.spin -= dt; spinX = Math.cos(TAU * C.spin.turns * (1 - Math.max(0, s.spin) / s.spinLen)); }

    // 시선 (감은 눈이라 작게)
    let gt = [0, 0];
    if (s.dizzy > 0) gt = [Math.cos(t * 14) * C.gaze.max, Math.sin(t * 14) * C.gaze.max * 0.8];
    else if (live) { const d = Math.hypot(dx, dy) || 1, m = Math.min(1, d / C.gaze.range) * C.gaze.max; gt = [(dx / d) * m, (dy / d) * m * 0.7]; }
    s.gx += (gt[0] - s.gx) * Math.min(1, dt * C.gaze.smooth);
    s.gy += (gt[1] - s.gy) * Math.min(1, dt * C.gaze.smooth);
    const squint = 1 - (1 - up) * C.dance.squint * L - (s.crouched ? 0.3 : 0);

    s.blush = Math.max(0, s.blush - dt * C.react.blushDecay);
    s.talk = Math.max(0, s.talk - dt);
    const beakS = 1 + (s.talk > 0 ? 0.1 * Math.abs(Math.sin(s.talk * 22)) : 0);
    const airLift = s.air ? clamp(-s.vy / C.hop.velocity, 0, 1) : 0;

    // 적용
    const f = (n) => n.toFixed(3);
    const [bx, by] = P.body, [kx, ky] = P.beak;
    el.lift.setAttribute('transform', `translate(0 ${f(s.y + danceY)}) translate(${P.spinX} 0) scale(${f(spinX)} 1) translate(${-P.spinX} 0)`);
    el.body.setAttribute('transform', `translate(${bx} ${by}) rotate(${f(rot)}) scale(${f(sx)} ${f(sy)}) translate(${-bx} ${-by})`);
    el.armL.setAttribute('transform', `rotate(${f(armL)} ${P.armL[0]} ${P.armL[1]})`);
    el.armR.setAttribute('transform', `rotate(${f(-armR)} ${P.armR[0]} ${P.armR[1]})`);
    el.comb.setAttribute('transform', `rotate(${f(s.comb)} ${P.comb[0]} ${P.comb[1]})`);
    el.wattle.setAttribute('transform', `rotate(${f(s.wat)} ${P.wattle[0]} ${P.wattle[1]})`);
    el.beak.setAttribute('transform', `translate(${kx} ${ky}) scale(${f(beakS)}) translate(${-kx} ${-ky})`);
    el.brow.setAttribute('transform', `translate(0 ${f(-airLift * 1.6 - (s.armHold > 0 ? 0.8 : 0))})`);
    el.eyes.setAttribute('transform', `translate(${f(s.gx)} ${f(s.gy)}) translate(0 ${P.eyeY}) scale(1 ${f(squint)}) translate(0 ${-P.eyeY})`);
    const bo = f(0.5 + 0.5 * s.blush);   // 볼 path 기본 opacity 0.5
    el.blush.firstElementChild.setAttribute('opacity', bo); el.blushL.firstElementChild.setAttribute('opacity', bo);
    el.feet.setAttribute('transform', `translate(0 ${s.air ? -1.2 : 0})`);
  }

  let raf = 0, last = 0;
  function loop(now) { frame(last ? (now - last) / 1000 : 0); last = now; raf = requestAnimationFrame(loop); }
  raf = requestAnimationFrame(loop);
  document.addEventListener('visibilitychange', () => { last = 0; });

  return {
    tap, pressStart, pressEnd, cancelPress, lookAt, lookAway, dizzy, cheer: cheerHop,
    setSpeed: (v) => { s.speed = v; },
    setIdle: (v) => { s.idle = v; },
    destroy: () => cancelAnimationFrame(raf),
  };
}

// 배경: 각 요소의 data-glow 이름으로 설정을 찾고, data-base(기본 transform) 뒤에 이동·회전·크기를 덧붙여요
function createGradientDrift(elements, { config = SUCCESS_BG_CONFIG } = {}) {
  const TAU = Math.PI * 2;
  const reduce = window.matchMedia?.('(prefers-reduced-motion: reduce)');
  const items = [...elements].map((el) => ({ el, c: config[el.dataset.glow], base: el.dataset.base || '' })).filter((i) => i.c);
  const st = { t: 0, speed: 1, on: 1 };
  let raf = 0, last = 0;
  function frame(dt) {
    const A = reduce?.matches ? 0 : st.on;
    st.t += Math.min(dt, 1 / 30) * st.speed * (A > 0 ? 1 : 0);
    for (const { el, c, base } of items) {
      const t = st.t + c.phase * 10;
      const x = Math.sin((t * TAU) / c.driftPeriod[0]) * c.drift[0];
      const y = Math.sin((t * TAU) / c.driftPeriod[1] + 1.3) * c.drift[1];
      const r = Math.sin((t * TAU) / c.rotatePeriod + c.phase) * c.rotate;
      const k = 1 + Math.sin((t * TAU) / c.scalePeriod + c.phase * 2) * c.scale;
      el.style.transform = `translate(${x.toFixed(2)}px, ${y.toFixed(2)}px) ${base} rotate(${r.toFixed(2)}deg) scale(${k.toFixed(4)})`;
    }
  }
  function loop(now) { frame(last ? (now - last) / 1000 : 0); last = now; raf = requestAnimationFrame(loop); }
  raf = requestAnimationFrame(loop);
  return { setSpeed: (v) => { st.speed = v; }, setIdle: (v) => { st.on = v; }, destroy: () => cancelAnimationFrame(raf) };
}

export { SUCCESS_MASCOT_CONFIG, SUCCESS_BG_CONFIG, createSuccessMascot, createGradientDrift };

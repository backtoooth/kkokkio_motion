/**
 * Kkokkio Sad Mascot (HOME-05-001 인증 실패) — 시무룩한 꼬끼 + 위로받기 엔진 (의존성 없음)
 * 사용법:
 *   const m = createSadMascot(svgElement, { onSay: (line) => updateBubble(line) });
 *   button.onpointerdown = () => m.pressStart();
 *   button.onpointerup   = () => m.pressEnd();       // 짧으면 토닥, 길면 꼭 안아 주기 → 기운 차림
 *   window.onpointermove = (e) => m.lookAt(e.clientX, e.clientY);
 * SVG에는 data-part="lift|body|head|eyes|eyes-happy|tear|comb|wattle|beak|arm-l|arm-r|feet|blush" 그룹이 있어야 해요.
 */
const SAD_MASCOT_CONFIG = {
  pivots: { body: [36, 99], head: [36, 84], comb: [34, 24], wattle: [31.9, 75.8], beak: [28.6, 57],
            armL: [21.5, 80], armR: [53, 80], tear: [41.2, 57.8], eyeY: 52.6, eyeCenter: [30.6, 52.6] },
  // 한숨 주기: 들이마심 → 길게 내쉬며 축 처짐 (위상 0~1)
  sigh:   { period: 5.2, inhale: [0, 0.3], exhale: [0.28, 0.9], lift: 0.035, drop: 0.03, headUp: 1.2, headDown: 2.2, armUp: 6, armDown: 4 },
  droop:  { tilt: 3, sink: 1 },         // 기운 없을 때 고개 기울기(°)·내려앉음(px)
  sway:   { period: 6.8, deg: 1.4 },
  resolve:{ every: 3, at: 0.55, nod: 5, arm: 26 },   // 한숨 3번마다 "내일 다시!" 다짐: 고개 끄덕 + 팔 불끈
  tear:   { period: 3.4, grow: [0, 0.3], fall: [0.55, 0.85], drop: 14, wipeWait: 2.2 },
  lean:   { deg: 2, range: 250, smooth: 5 },
  head:   { stiffness: 120, damping: 11 },
  comb:   { stiffness: 160, damping: 7, follow: 0.9, kickTakeoff: 140, kickLand: -180 },
  wattle: { stiffness: 55, damping: 2.6, kickTakeoff: -160, kickLand: 220 },
  arm:    { stiffness: 220, damping: 12, hang: -4, up: 70, land: -220, hug: -10 },
  squash: { stiffness: 400, damping: 15, land: -2.2 },
  hop:    { velocity: 170, big: 290, gravity: 1500, anticipation: 0.1, anticipationKick: -1.6, stretch: 0.06 },
  blink:  { min: 2.6, max: 5.5, duration: 0.18 },
  gaze:   { max: 1.2, range: 140, smooth: 10, down: 0.6 },
  press:  { hold: 0.45, squeeze: 0.08 },
  cheer:  { hold: 3.5, recover: 0.25 },   // 기운 차린 뒤 3.5초 유지, 초당 0.25씩 다시 시무룩
  dizzy:  { taps: 4, window: 1.4, duration: 1.1, deg: 8, hz: 6, flail: 24 },
  react:  { blushDecay: 1, talk: 0.6 },
  reducedMotion: { idle: 0, hopScale: 0.35 },
  lines: {
    idle:  { a: '오늘은 아쉬웠어', b: '내일 다시 해보자꼬!' },
    tap: [
      { a: '토닥토닥…', b: '고맙다꼬' },
      { a: '괜찮다꼬…', b: '내일은 꼭 일어나자꼬!' },
      { a: '훌쩍…', b: '다음엔 같이 성공하자꼬' },
    ],
    hug:   { a: '따뜻하다꼬…', b: '' },
    long:  { a: '힘이 난다꼬!', b: '내일은 꼭 성공하자꼬!' },
    dizzy: { a: '어지럽다꼬…', b: '울 힘도 없다꼬' },
  },
};

function createSadMascot(svg, { onSay = () => {}, config = SAD_MASCOT_CONFIG } = {}) {
  const C = config, P = C.pivots, TAU = Math.PI * 2;
  const q = (n) => svg.querySelector(`[data-part="${n}"]`);
  const el = { lift: q('lift'), body: q('body'), head: q('head'), eyes: q('eyes'), happy: q('eyes-happy'), tear: q('tear'),
               comb: q('comb'), wattle: q('wattle'), beak: q('beak'), armL: q('arm-l'), armR: q('arm-r'), feet: q('feet'), blush: q('blush') };
  const rand = (a, b) => a + Math.random() * (b - a);
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const bump = (x, [a, b]) => (x > a && x < b ? Math.sin((Math.PI * (x - a)) / (b - a)) : 0);
  const ramp = (x, [a, b]) => clamp((x - a) / (b - a), 0, 1);
  const reduce = window.matchMedia?.('(prefers-reduced-motion: reduce)');

  const s = {
    t: 0, speed: 1, idle: 1, cycleT: 0, cycle: 0,
    y: 0, vy: 0, air: false, jumpIn: -1, jumpV: 0, sq: 0, vsq: 0,
    head: 0, vHead: 0, comb: 0, vComb: 0, wat: 0, vWat: 0, arm: 0, vArm: 0,
    lean: 0, gx: 0, gy: 0, blinkIn: rand(C.blink.min, C.blink.max), blinkT: -1,
    sad: 1, cheerHold: 0, tearT: 0, blush: 0, talk: 0, dizzy: 0,
    pointer: null, pointerAt: -99, pressing: false, pressAt: 0, hugging: false, taps: [], lineIdx: -1,
  };

  function spring(x, v, target, k, d, dt) {
    const h = dt / 2;
    for (let i = 0; i < 2; i++) { v += (-k * (x - target) - d * v) * h; x += v * h; }
    return [x, v];
  }
  const say = (line) => { s.talk = C.react.talk; onSay(line); };

  function hop(v) {
    if (s.air || s.jumpIn >= 0) { s.vComb += 60; s.vWat += 80; return; }
    s.vsq += C.hop.anticipationKick;
    s.jumpIn = C.hop.anticipation;
    s.jumpV = v * (reduce?.matches ? C.reducedMotion.hopScale : 1);
  }
  const wipeTear = () => { s.tearT = -C.tear.wipeWait; };
  function dizzy() { s.taps = []; s.dizzy = C.dizzy.duration; s.vWat += 200; s.vComb += 150; wipeTear(); say(C.lines.dizzy); }
  function tap() {   // 토닥: 살짝 폴짝, 눈물 쏙, 볼 빨개짐
    s.taps = s.taps.filter((x) => s.t - x < C.dizzy.window);
    s.taps.push(s.t);
    if (s.taps.length >= C.dizzy.taps) { dizzy(); return; }
    hop(C.hop.velocity); s.blush = 1; wipeTear(); s.vHead -= 40;
    s.lineIdx = (s.lineIdx + 1) % C.lines.tap.length;
    say(C.lines.tap[s.lineIdx]);
  }
  function pressStart() { s.pressing = true; s.pressAt = s.t; }
  function pressEnd() {
    if (!s.pressing) return;
    s.pressing = false;
    if (s.hugging) {   // 꼭 안아 주면 기운을 차려요: 팔 번쩍 큰 점프
      s.hugging = false; s.sad = 0; s.cheerHold = C.cheer.hold; s.blush = 1; wipeTear();
      hop(C.hop.big); say(C.lines.long);
    } else tap();
  }
  function cancelPress() { s.pressing = false; s.hugging = false; }
  function lookAt(x, y) { s.pointer = [x, y]; s.pointerAt = s.t; }
  function lookAway() { s.pointer = null; }

  function frame(rawDt) {
    const dt = Math.min(rawDt, 1 / 30) * s.speed;
    s.t += dt;
    const t = s.t;
    const A = reduce?.matches ? C.reducedMotion.idle : s.idle;
    if (s.pressing && !s.hugging && t - s.pressAt > C.press.hold) { s.hugging = true; s.blush = 1; wipeTear(); say(C.lines.hug); }

    // 기운: 위로받으면 0, 잠시 뒤 천천히 다시 1
    if (s.cheerHold > 0) s.cheerHold -= dt;
    else s.sad = Math.min(1, s.sad + dt * C.cheer.recover);
    const sad = s.sad;

    // ── 한숨 주기 (안기는 중·어지러움 중엔 쉼)
    const loopOn = A > 0 && !s.hugging && s.dizzy <= 0;
    if (loopOn) s.cycleT += dt;
    const ph = (s.cycleT % C.sigh.period) / C.sigh.period;
    const cyc = Math.floor(s.cycleT / C.sigh.period);
    const L = (loopOn ? A : 0) * (0.4 + 0.6 * sad);
    const inhale = bump(ph, C.sigh.inhale) * L;
    const exhale = bump(ph, C.sigh.exhale) * L;
    // 다짐: 한숨 끝 무렵 고개 끄덕 + 팔 불끈 (3번에 1번)
    const resolving = loopOn && sad > 0.6 && cyc % C.resolve.every === C.resolve.every - 1;
    const resolve = resolving ? bump(ph, [C.resolve.at, C.resolve.at + 0.25]) : 0;
    if (resolving && cyc !== s.cycle && ph > C.resolve.at) { s.cycle = cyc; s.vComb += 90; s.vWat += 100; }

    // 포인터
    const box = svg.getBoundingClientRect();
    const ex = box.left + (P.eyeCenter[0] / 72) * box.width, ey = box.top + (P.eyeCenter[1] / 110) * box.height;
    const live = s.pointer && t - s.pointerAt < 2.5;
    let dx = 0, dy = 0;
    if (live) { dx = s.pointer[0] - ex; dy = s.pointer[1] - ey; }
    s.lean += ((live ? clamp(dx / C.lean.range, -1, 1) * C.lean.deg : 0) - s.lean) * Math.min(1, dt * C.lean.smooth);

    let shake = 0;
    if (s.dizzy > 0) {
      s.dizzy -= dt;
      shake = Math.sin(t * TAU * C.dizzy.hz) * C.dizzy.deg * Math.sin(Math.PI * clamp(s.dizzy / C.dizzy.duration, 0, 1));
    }
    const rot = Math.sin((t * TAU) / C.sway.period) * C.sway.deg * A + s.lean + shake;

    // 점프
    if (s.jumpIn >= 0) {
      s.jumpIn -= dt;
      if (s.jumpIn < 0) { s.vy = -s.jumpV; s.air = true; s.vComb += C.comb.kickTakeoff; s.vWat += C.wattle.kickTakeoff; }
    }
    if (s.air) {
      s.vy += C.hop.gravity * dt; s.y += s.vy * dt;
      if (s.y >= 0) { s.y = 0; s.vy = 0; s.air = false; s.vsq += C.squash.land; s.vComb += C.comb.kickLand; s.vWat += C.wattle.kickLand; s.vArm += C.arm.land; }
    }

    // 몸: 들숨에 부풀고 날숨에 축 (안기는 중엔 꼭 눌림)
    [s.sq, s.vsq] = spring(s.sq, s.vsq, s.hugging ? -C.press.squeeze : 0, C.squash.stiffness, C.squash.damping, dt);
    const stretch = s.air ? clamp(-s.vy / C.hop.velocity, -1, 1) * C.hop.stretch : 0;
    const sy = 1 + inhale * C.sigh.lift - exhale * C.sigh.drop + s.sq + stretch;
    const sx = 1 - inhale * C.sigh.lift * 0.5 + exhale * C.sigh.drop * 0.6 - s.sq * 0.6 - stretch * 0.5;

    // 고개: 기운 없으면 옆으로 기울고 내려앉음, 한숨에 숙임, 다짐에 끄덕
    const tilt = C.droop.tilt * sad + exhale * C.sigh.headDown - inhale * C.sigh.headUp + resolve * C.resolve.nod - (s.hugging ? 4 : 0);
    [s.head, s.vHead] = spring(s.head, s.vHead, tilt, C.head.stiffness, C.head.damping, dt);
    const headY = C.droop.sink * sad + exhale * 0.8 - inhale * 0.8;

    // 볏·육수
    [s.comb, s.vComb] = spring(s.comb, s.vComb, -(rot + s.head) * C.comb.follow, C.comb.stiffness, C.comb.damping, dt);
    [s.wat, s.vWat] = spring(s.wat, s.vWat, -(rot + s.head), C.wattle.stiffness, C.wattle.damping, dt);

    // 팔: 축 늘어짐 → 한숨 따라 들썩 · 다짐에 불끈 · 점프·기운 차리면 번쩍 · 안기면 오므림
    let armTarget = C.arm.hang * sad + inhale * C.sigh.armUp - exhale * C.sigh.armDown + resolve * C.resolve.arm;
    if (s.jumpIn >= 0 || s.hugging) armTarget = C.arm.hug;
    if (s.air) armTarget = sad < 0.5 ? C.arm.up : C.arm.up * 0.4;
    else if (s.cheerHold > 0) armTarget = 22;
    [s.arm, s.vArm] = spring(s.arm, s.vArm, armTarget, C.arm.stiffness, C.arm.damping, dt);
    let flail = 0;
    if (s.dizzy > 0) flail = Math.sin(t * TAU * C.dizzy.hz * 1.3) * C.dizzy.flail * Math.sin(Math.PI * clamp(s.dizzy / C.dizzy.duration, 0, 1));

    // 눈물: 맺히고 → 볼을 타고 떨어지고 → 다시 맺힘 (기운 없을 때만)
    s.tearT += dt;
    let tearS = 0, tearY = 0, tearO = 0;
    if (s.tearT >= 0 && sad > 0.5) {
      const tp = (s.tearT % C.tear.period) / C.tear.period;
      tearS = Math.min(1, ramp(tp, C.tear.grow) * 1.15);
      const fp = ramp(tp, C.tear.fall);
      tearY = fp * fp * C.tear.drop;
      tearO = (1 - fp) * clamp((sad - 0.5) * 2, 0, 1);
    }

    // 깜빡임 (느리게)
    let lid = 1;
    if (s.blinkT >= 0) {
      s.blinkT += dt;
      const p = s.blinkT / C.blink.duration;
      if (p >= 1) { s.blinkT = -1; s.blinkIn = rand(C.blink.min, C.blink.max); }
      else lid = 1 - 0.9 * Math.sin(Math.PI * p);
    } else if ((s.blinkIn -= dt) <= 0) s.blinkT = 0;

    // 시선: 기운 없으면 살짝 아래, 포인터 쪽으로
    let gt = [0, C.gaze.down * sad];
    if (s.dizzy > 0) gt = [Math.cos(t * 14) * C.gaze.max, Math.sin(t * 14) * C.gaze.max * 0.8];
    else if (live) { const d = Math.hypot(dx, dy) || 1, mg = Math.min(1, d / C.gaze.range) * C.gaze.max; gt = [(dx / d) * mg, (dy / d) * mg * 0.7]; }
    s.gx += (gt[0] - s.gx) * Math.min(1, dt * C.gaze.smooth);
    s.gy += (gt[1] - s.gy) * Math.min(1, dt * C.gaze.smooth);
    s.blush = Math.max(0, s.blush - dt * C.react.blushDecay);
    s.talk = Math.max(0, s.talk - dt);
    const beakS = 1 + (s.talk > 0 ? 0.08 * Math.abs(Math.sin(s.talk * 22)) : 0);
    const happy = (s.hugging || s.cheerHold > 0) && s.dizzy <= 0;

    // 적용
    const f = (n) => n.toFixed(3);
    const [bx, by] = P.body, [hx, hy] = P.head, [kx, ky] = P.beak, [tx, ty] = P.tear;
    el.lift.setAttribute('transform', `translate(0 ${f(s.y)})`);
    el.body.setAttribute('transform', `translate(${bx} ${by}) rotate(${f(rot)}) scale(${f(sx)} ${f(sy)}) translate(${-bx} ${-by})`);
    el.head.setAttribute('transform', `translate(0 ${f(headY)}) rotate(${f(s.head)} ${hx} ${hy})`);
    el.armL.setAttribute('transform', `rotate(${f(s.arm + flail)} ${P.armL[0]} ${P.armL[1]})`);
    el.armR.setAttribute('transform', `rotate(${f(-s.arm + flail)} ${P.armR[0]} ${P.armR[1]})`);
    el.comb.setAttribute('transform', `rotate(${f(s.comb)} ${P.comb[0]} ${P.comb[1]})`);
    el.wattle.setAttribute('transform', `rotate(${f(s.wat)} ${P.wattle[0]} ${P.wattle[1]})`);
    el.beak.setAttribute('transform', `translate(${kx} ${ky}) scale(${f(beakS)}) translate(${-kx} ${-ky})`);
    el.eyes.setAttribute('visibility', happy ? 'hidden' : 'visible');
    el.happy.setAttribute('visibility', happy ? 'visible' : 'hidden');
    el.eyes.setAttribute('transform', `translate(${f(s.gx)} ${f(s.gy)}) translate(0 ${P.eyeY}) scale(1 ${f(lid)}) translate(0 ${-P.eyeY})`);
    el.tear.setAttribute('transform', `translate(${f(tearY * 0.12)} ${f(tearY)}) translate(${tx} ${ty}) scale(${f(tearS * (1 - tearY / C.tear.drop * 0.2))} ${f(tearS * (1 + tearY / C.tear.drop * 0.25))}) translate(${-tx} ${-ty})`);
    el.tear.setAttribute('opacity', f(tearO));
    el.feet.setAttribute('transform', `translate(0 ${s.air ? -1.2 : 0})`);
    el.blush.setAttribute('opacity', f(0.5 + 0.5 * s.blush));
  }

  let raf = 0, last = 0;
  function loop(now) { frame(last ? (now - last) / 1000 : 0); last = now; raf = requestAnimationFrame(loop); }
  raf = requestAnimationFrame(loop);
  document.addEventListener('visibilitychange', () => { last = 0; });

  return {
    tap, pressStart, pressEnd, cancelPress, lookAt, lookAway, dizzy,
    setSpeed: (v) => { s.speed = v; },
    setIdle: (v) => { s.idle = v; },
    destroy: () => cancelAnimationFrame(raf),
  };
}

export { SAD_MASCOT_CONFIG, createSadMascot };

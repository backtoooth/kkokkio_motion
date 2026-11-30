/**
 * Kkokkio Sleep Mascot (HOME-01-001 알람 꺼짐) — 앉아서 조는 꼬끼 엔진 (의존성 없음)
 * 사용법:
 *   const m = createSleepMascot(svgElement, { onSay: (line) => updateBubble(line) });
 *   button.onpointerdown = () => m.pressStart();
 *   button.onpointerup   = () => m.pressEnd();       // 짧으면 탭(잠꼬대·깜짝), 길면 기지개
 *   window.onpointermove = (e) => m.lookAt(e.clientX, e.clientY);
 * SVG에는 data-part="lift|body|head|eyes-closed|eyes-open|comb|wattle|beak|arm-l|arm-r|foot-l|foot-r|blush|zzz" 그룹이 있어야 해요.
 * zzz 그룹 안의 <text> 3개를 엔진이 띄워 올려요.
 */
const SLEEP_MASCOT_CONFIG = {
  // 피벗 (viewBox 0 -6 72 110, Figma 캐릭터 좌표 그대로)
  pivots: { body: [33.5, 98], head: [32, 82], comb: [38, 23], wattle: [30, 63], beak: [28, 59.5],
            armL: [19.6, 77], armR: [49.2, 78.6], footL: [20, 93], footR: [39, 94], eyeY: 50.5, eyeCenter: [30, 50.5] },
  sleep:  { period: 4.2, scaleY: 0.03, scaleX: 0.016, headNod: 2.6, headDrop: 0.6, beakPuff: 0.06, armSway: 2 },
  doze:   { min: 7, max: 11, droop: 7, sink: 1.6, kick: -260 },   // 꾸벅: 천천히 고개가 떨어졌다가 화들짝 제자리
  sway:   { period: 6.5, deg: 1.2 },
  lean:   { deg: 1.5, range: 250, smooth: 3 },
  zzz:    { count: 3, period: 3.6, rise: 22, drift: 8, from: [64, 30], size: [7, 12] },
  head:   { stiffness: 90, damping: 9 },
  comb:   { stiffness: 160, damping: 7, follow: 0.9, kickStartle: 160, kickLand: -140 },
  wattle: { stiffness: 55, damping: 2.6, kickStartle: -150, kickLand: 180 },
  arm:    { stiffness: 200, damping: 12, startle: 24, stretch: 62 },
  foot:   { stiffness: 220, damping: 10, kick: 260 },
  squash: { stiffness: 380, damping: 15, land: -2 },
  hop:    { velocity: 150, gravity: 1500, anticipation: 0.07, anticipationKick: -1.2 },
  wake:   { open: 0.6, full: 1, tapAwake: 1.7, dizzyAwake: 2.4, openSpeed: 9, closeSpeed: 2.2 },
  gaze:   { max: 1.2, range: 140, smooth: 10 },
  press:  { hold: 0.45, stretchY: 0.08, yawn: 0.35 },
  dizzy:  { taps: 4, window: 1.4, duration: 0.9, deg: 6, hz: 5 },
  react:  { blushDecay: 0.8, talk: 0.6 },
  reducedMotion: { idle: 0, hopScale: 0.35 },
  lines: {   // a = 첫 줄, b = 둘째 줄 (Figma 말풍선은 두 줄 모두 보통 굵기)
    idle:  { a: '오늘은 알람 쉬는 날!', b: '푹 자자꼬, 쿨쿨' },
    tap: [
      { a: '으음…?', b: '5분만 더 잘래꼬' },
      { a: '쿨… 쿨…', b: '음냐, 모이 맛있다꼬…' },
      { a: '오늘은 쉬는 날이라꼬', b: '깨우지 말라꼬~' },
    ],
    stretch: { a: '하아암~', b: '기지개 쭉 폈다꼬' },
    long:  { a: '하암…', b: '다시 잔다꼬, 쿨쿨' },
    dizzy: { a: '알았다꼬…', b: '일어났다꼬… 아니 잘래꼬' },
  },
};

function createSleepMascot(svg, { onSay = () => {}, config = SLEEP_MASCOT_CONFIG } = {}) {
  const C = config, P = C.pivots, TAU = Math.PI * 2;
  const q = (n) => svg.querySelector(`[data-part="${n}"]`);
  const el = { lift: q('lift'), body: q('body'), head: q('head'), closed: q('eyes-closed'), open: q('eyes-open'),
               comb: q('comb'), wattle: q('wattle'), beak: q('beak'), armL: q('arm-l'), armR: q('arm-r'),
               footL: q('foot-l'), footR: q('foot-r'), blush: q('blush'), zzz: q('zzz') };
  const zs = [...el.zzz.querySelectorAll('text')];
  const rand = (a, b) => a + Math.random() * (b - a);
  const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  const ease = (x) => x * x * (3 - 2 * x);
  const reduce = window.matchMedia?.('(prefers-reduced-motion: reduce)');

  const s = {
    t: 0, speed: 1, idle: 1,
    y: 0, vy: 0, air: false, jumpIn: -1, jumpV: 0, sq: 0, vsq: 0,
    head: 0, vHead: 0, comb: 0, vComb: 0, wat: 0, vWat: 0, arm: 0, vArm: 0, foot: 0, vFoot: 0,
    lean: 0, gx: 0, gy: 0,
    dozeIn: rand(C.doze.min, C.doze.max), dozeT: -1,
    awake: 0, open: 0, openTarget: 0, zFade: 1, blush: 0, talk: 0, dizzy: 0,
    pointer: null, pointerAt: -99, pressing: false, pressAt: 0, stretching: false, taps: [], lineIdx: -1,
  };

  function spring(x, v, target, k, d, dt) {
    const h = dt / 2;
    for (let i = 0; i < 2; i++) { v += (-k * (x - target) - d * v) * h; x += v * h; }
    return [x, v];
  }
  const say = (line) => { s.talk = C.react.talk; onSay(line); };

  function hop(v) {
    if (s.air || s.jumpIn >= 0) return;
    s.vsq += C.hop.anticipationKick;
    s.jumpIn = C.hop.anticipation;
    s.jumpV = v * (reduce?.matches ? C.reducedMotion.hopScale : 1);
  }
  // 깜짝: 고개가 번쩍 들리고 팔·발이 움찔, 눈을 반쯤 떠요
  function startle(open, awake) {
    s.dozeT = -1; s.dozeIn = rand(C.doze.min, C.doze.max);
    s.vHead -= 120; s.vComb += C.comb.kickStartle; s.vWat += C.wattle.kickStartle;
    s.vArm += C.arm.startle * 10; s.vFoot += C.foot.kick;
    s.openTarget = open; s.awake = awake;
  }
  function dizzy() {   // 연타: 완전히 깨서 고개 도리도리, 그러고는 다시 꾸벅
    s.taps = []; s.dizzy = C.dizzy.duration; s.blush = 1;
    startle(C.wake.full, C.wake.dizzyAwake); hop(C.hop.velocity * 1.2);
    say(C.lines.dizzy);
  }
  function tap() {
    s.taps = s.taps.filter((x) => s.t - x < C.dizzy.window);
    s.taps.push(s.t);
    if (s.taps.length >= C.dizzy.taps) { dizzy(); return; }
    s.lineIdx = (s.lineIdx + 1) % C.lines.tap.length;
    // 두 번째 대사는 잠꼬대: 눈을 뜨지 않고 꼼지락만
    if (s.lineIdx === 1) { s.vHead += 60; s.vComb += 80; s.vFoot += C.foot.kick * 0.6; s.blush = 0.6; }
    else { startle(C.wake.open, C.wake.tapAwake); hop(C.hop.velocity); s.blush = 1; }
    say(C.lines.tap[s.lineIdx]);
  }
  function pressStart() { s.pressing = true; s.pressAt = s.t; }
  function pressEnd() {
    if (!s.pressing) return;
    s.pressing = false;
    if (s.stretching) {   // 기지개 끝 → 털썩 앉으며 다시 잠
      s.stretching = false; s.vsq += C.squash.land; s.vArm -= 200; s.vFoot += C.foot.kick * 0.5;
      s.openTarget = 0; s.awake = 0; s.dozeIn = 1.2;
      say(C.lines.long);
    } else tap();
  }
  function cancelPress() { s.pressing = false; s.stretching = false; }
  function lookAt(x, y) { s.pointer = [x, y]; s.pointerAt = s.t; }
  function lookAway() { s.pointer = null; }

  function frame(rawDt) {
    const dt = Math.min(rawDt, 1 / 30) * s.speed;
    s.t += dt;
    const t = s.t;
    const A = reduce?.matches ? C.reducedMotion.idle : s.idle;
    if (s.pressing && !s.stretching && t - s.pressAt > C.press.hold) {
      s.stretching = true; s.dozeT = -1; s.openTarget = 0; s.awake = 0; s.blush = 1; say(C.lines.stretch);
    }

    // ── 잠: 느린 숨 (들숨에 고개 들고, 날숨에 꾸벅)
    const asleep = s.awake <= 0 && !s.stretching && s.dizzy <= 0;
    const br = Math.sin((t * TAU) / C.sleep.period) * A;            // −1 … 1
    const sway = Math.sin((t * TAU) / C.sway.period) * C.sway.deg * A;

    // 꾸벅: 천천히 떨어졌다가(1.6s) 화들짝 원위치
    let droop = 0;
    if (asleep && A > 0) {
      if (s.dozeT < 0 && (s.dozeIn -= dt) <= 0) s.dozeT = 0;
      if (s.dozeT >= 0) {
        s.dozeT += dt;
        droop = ease(clamp(s.dozeT / C.doze.sink, 0, 1)) * C.doze.droop;
        if (s.dozeT >= C.doze.sink) {
          s.dozeT = -1; s.dozeIn = rand(C.doze.min, C.doze.max);
          s.vHead += C.doze.kick; s.vComb += C.comb.kickStartle; s.vWat += 120; s.vFoot += C.foot.kick * 0.5;
        }
      }
    }

    // 깨어 있는 시간 · 눈 뜨기
    if (s.awake > 0) { s.awake -= dt; if (s.awake <= 0) { s.openTarget = 0; s.dozeIn = 0.6; } }
    const os = s.openTarget > s.open ? C.wake.openSpeed : C.wake.closeSpeed;
    s.open += (s.openTarget - s.open) * Math.min(1, dt * os);

    // 포인터: 자는 중엔 살짝 그쪽으로 몸만 기울고, 깨어 있으면 눈도 따라가요
    const box = svg.getBoundingClientRect();
    const ex = box.left + (P.eyeCenter[0] / 72) * box.width, ey = box.top + ((P.eyeCenter[1] + 6) / 110) * box.height;
    const live = s.pointer && t - s.pointerAt < 2.5;
    let dx = 0, dy = 0;
    if (live) { dx = s.pointer[0] - ex; dy = s.pointer[1] - ey; }
    s.lean += ((live ? clamp(dx / C.lean.range, -1, 1) * C.lean.deg : 0) - s.lean) * Math.min(1, dt * C.lean.smooth);

    let shake = 0;
    if (s.dizzy > 0) {
      s.dizzy -= dt;
      shake = Math.sin(t * TAU * C.dizzy.hz) * C.dizzy.deg * Math.sin(Math.PI * clamp(s.dizzy / C.dizzy.duration, 0, 1));
    }
    const rot = sway + s.lean;

    // 점프 (앉은 채 폴짝)
    if (s.jumpIn >= 0) {
      s.jumpIn -= dt;
      if (s.jumpIn < 0) { s.vy = -s.jumpV; s.air = true; }
    }
    if (s.air) {
      s.vy += C.hop.gravity * dt; s.y += s.vy * dt;
      if (s.y >= 0) { s.y = 0; s.vy = 0; s.air = false; s.vsq += C.squash.land; s.vComb += C.comb.kickLand; s.vWat += C.wattle.kickLand; s.vFoot += C.foot.kick * 0.4; }
    }

    // 몸: 숨 + 기지개 늘어남
    [s.sq, s.vsq] = spring(s.sq, s.vsq, s.stretching ? C.press.stretchY : 0, C.squash.stiffness, C.squash.damping, dt);
    const breathY = asleep ? br * C.sleep.scaleY : br * C.sleep.scaleY * 0.4;
    const sy = 1 + breathY + s.sq;
    const sx = 1 - (asleep ? br * C.sleep.scaleX : 0) - s.sq * 0.5;

    // 고개: 날숨에 숙이고, 꾸벅, 깨어 있으면 들고, 도리도리 (s.head는 숙인 각도)
    const nod = asleep ? (-br * 0.5 + 0.5) * C.sleep.headNod + droop : (s.stretching ? -6 : -2 * s.open);
    [s.head, s.vHead] = spring(s.head, s.vHead, nod, C.head.stiffness, C.head.damping, dt);
    const headRot = -s.head + shake;   // 얼굴이 왼쪽을 보고 있어서, 숙이면 반시계(−)
    const headY = asleep ? (-br * 0.5 + 0.5) * C.sleep.headDrop + droop * 0.12 : 0;

    // 볏·육수
    [s.comb, s.vComb] = spring(s.comb, s.vComb, -(rot + headRot) * C.comb.follow, C.comb.stiffness, C.comb.damping, dt);
    [s.wat, s.vWat] = spring(s.wat, s.vWat, -(rot + headRot), C.wattle.stiffness, C.wattle.damping, dt);

    // 팔·발
    const armTarget = s.stretching ? C.arm.stretch : (asleep ? br * C.sleep.armSway : 6 * s.open);
    [s.arm, s.vArm] = spring(s.arm, s.vArm, armTarget, C.arm.stiffness, C.arm.damping, dt);
    [s.foot, s.vFoot] = spring(s.foot, s.vFoot, s.stretching ? -10 : 0, C.foot.stiffness, C.foot.damping, dt);

    // 부리: 자면서 숨 따라 살짝, 하품하면 크게
    s.talk = Math.max(0, s.talk - dt);
    let beakSy = 1 + (asleep ? (br * 0.5 + 0.5) * C.sleep.beakPuff : 0);
    if (s.stretching) beakSy += C.press.yawn * clamp((t - s.pressAt - C.press.hold) * 3, 0, 1);
    else if (s.talk > 0 && s.open > 0.3) beakSy += 0.1 * Math.abs(Math.sin(s.talk * 22));

    // 시선 (깨어 있을 때만)
    let gt = [0, 0];
    if (s.dizzy > 0) gt = [Math.cos(t * 14) * C.gaze.max, Math.sin(t * 14) * C.gaze.max * 0.8];
    else if (live && s.open > 0.3) { const d = Math.hypot(dx, dy) || 1, mg = Math.min(1, d / C.gaze.range) * C.gaze.max; gt = [(dx / d) * mg, (dy / d) * mg * 0.7]; }
    s.gx += (gt[0] - s.gx) * Math.min(1, dt * C.gaze.smooth);
    s.gy += (gt[1] - s.gy) * Math.min(1, dt * C.gaze.smooth);
    s.blush = Math.max(0, s.blush - dt * C.react.blushDecay);

    // Zzz: 자는 동안만 차례로 떠올라요
    s.zFade += ((asleep && A > 0 ? 1 : 0) - s.zFade) * Math.min(1, dt * (asleep ? 1.5 : 8));
    zs.forEach((z, i) => {
      const p = (((t / C.zzz.period) + i / C.zzz.count) % 1);
      const x = C.zzz.from[0] + p * C.zzz.drift + Math.sin(p * TAU) * 1.5;
      const y = C.zzz.from[1] - p * C.zzz.rise;
      const k = (C.zzz.size[0] + (C.zzz.size[1] - C.zzz.size[0]) * p) / 10;
      const o = Math.sin(Math.PI * p) * s.zFade;
      z.setAttribute('transform', `translate(${x.toFixed(2)} ${y.toFixed(2)}) rotate(${(-12 + p * 18).toFixed(1)}) scale(${k.toFixed(3)})`);
      z.setAttribute('opacity', o.toFixed(3));
    });

    // 적용
    const f = (n) => n.toFixed(3);
    const [bx, by] = P.body, [hx, hy] = P.head, [kx, ky] = P.beak;
    el.lift.setAttribute('transform', `translate(0 ${f(s.y)})`);
    el.body.setAttribute('transform', `translate(${bx} ${by}) rotate(${f(rot)}) scale(${f(sx)} ${f(sy)}) translate(${-bx} ${-by})`);
    el.head.setAttribute('transform', `translate(0 ${f(headY)}) rotate(${f(headRot)} ${hx} ${hy})`);
    el.comb.setAttribute('transform', `rotate(${f(s.comb)} ${P.comb[0]} ${P.comb[1]})`);
    el.wattle.setAttribute('transform', `rotate(${f(s.wat)} ${P.wattle[0]} ${P.wattle[1]})`);
    el.beak.setAttribute('transform', `translate(${kx} ${ky}) scale(1 ${f(beakSy)}) translate(${-kx} ${-ky})`);
    el.armL.setAttribute('transform', `rotate(${f(s.arm)} ${P.armL[0]} ${P.armL[1]})`);
    el.armR.setAttribute('transform', `rotate(${f(-s.arm)} ${P.armR[0]} ${P.armR[1]})`);
    el.footL.setAttribute('transform', `rotate(${f(-s.foot * 0.08)} ${P.footL[0]} ${P.footL[1]})`);
    el.footR.setAttribute('transform', `rotate(${f(s.foot * 0.08)} ${P.footR[0]} ${P.footR[1]})`);
    const op = clamp(s.open, 0, 1);
    el.closed.setAttribute('visibility', op < 0.15 ? 'visible' : 'hidden');
    el.open.setAttribute('visibility', op >= 0.15 ? 'visible' : 'hidden');
    el.open.setAttribute('transform', `translate(${f(s.gx)} ${f(s.gy)}) translate(0 ${P.eyeY}) scale(1 ${f(Math.max(0.15, op))}) translate(0 ${-P.eyeY})`);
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

export { SLEEP_MASCOT_CONFIG, createSleepMascot };

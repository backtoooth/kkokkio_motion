/* E21 v2 · borderSweep — 미션 CTA 버튼 테두리 빛줄기 (웹 프로토타입용)
 * iOS의 BorderSweep.swift와 같은 값 · 같은 계산이에요. 값을 바꾸면 두 파일을 같이 바꿔 주세요.
 *
 * 한 주기 4040ms:
 *   0–630      정지
 *   630–710    scale 1 → 1.025 (80ms, decelerate)
 *   930–2530   빛줄기: 오른쪽 가운데에서 시계 방향 1.33바퀴(한 바퀴 1.2초), 길이 둘레의 28%, 두께 2pt, linear
 *              나타남 150ms(short1) · 사라짐 마지막 300ms(medium1)
 *   2890–2970  scale 1.025 → 1 (80ms, standard · 커지기와 같은 속도)
 *   2970–4040  정지
 * 버튼 위에 얹는 장식 층이라 버튼의 크기 · 색 · 글자 · 누르는 영역은 바뀌지 않아요.
 */
const BorderSweep = (() => {
  const SPEC = {
    cycle: 4040, growStart: 630, growDur: 80, peakScale: 1.025,
    sweepStart: 930, sweepDur: 1600, laps: 1.33, length: 0.28, fadeIn: 150, fadeOut: 300,
    backStart: 2890, backDur: 80, lineWidth: 2, glowWidth: 6, glowBlur: 3, segments: 12, pad: 12,
  };
  const bez = (x1, y1, x2, y2) => (x) => {
    if (x <= 0) return 0; if (x >= 1) return 1;
    const cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx;
    const cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by;
    let t = x;
    for (let i = 0; i < 8; i++) { const fx = ((ax * t + bx) * t + cx) * t - x, d = (3 * ax * t + 2 * bx) * t + cx; if (Math.abs(fx) < 1e-5 || !d) break; t -= fx / d; }
    return ((ay * t + by) * t + cy) * t;
  };
  const decelerate = bez(.2, .8, .2, 1), standard = bez(.65, 0, .35, 1);

  /** 한 주기 안의 시각 t(ms) → { scale, head(바퀴 수, 없으면 -1), alpha } */
  function frame(t) {
    const S = SPEC; let scale = 1;
    if (t >= S.growStart && t < S.growStart + S.growDur) scale = 1 + (S.peakScale - 1) * decelerate((t - S.growStart) / S.growDur);
    else if (t >= S.growStart + S.growDur && t < S.backStart) scale = S.peakScale;
    else if (t >= S.backStart && t < S.backStart + S.backDur) scale = S.peakScale - (S.peakScale - 1) * standard((t - S.backStart) / S.backDur);
    let head = -1, alpha = 0; const s = t - S.sweepStart;
    if (s >= 0 && s <= S.sweepDur) {
      head = S.laps * s / S.sweepDur;
      alpha = Math.min(1, s / S.fadeIn) * (s > S.sweepDur - S.fadeOut ? Math.max(0, (S.sweepDur - s) / S.fadeOut) : 1);
    }
    return { scale, head, alpha };
  }

  // 오른쪽 가운데에서 시계 방향으로 한 바퀴 (모서리 r)
  const lap = (w, h, r) => `L${w} ${h - r} A${r} ${r} 0 0 1 ${w - r} ${h} L${r} ${h} A${r} ${r} 0 0 1 0 ${h - r} L0 ${r} A${r} ${r} 0 0 1 ${r} 0 L${w - r} 0 A${r} ${r} 0 0 1 ${w} ${r} L${w} ${h / 2}`;
  const NS = 'http://www.w3.org/2000/svg';
  let uid = 0;

  /** 버튼 안에 빛줄기 층을 붙여요. radius를 빼면 알약(높이의 절반). 버튼은 position: relative여야 해요. */
  function attach(btn, { color = '#FFFFFF', radius = null } = {}) {
    const S = SPEC, svg = document.createElementNS(NS, 'svg'), fid = 'bs-glow-' + (++uid);
    svg.setAttribute('aria-hidden', 'true');
    svg.style.cssText = 'position:absolute;pointer-events:none;overflow:visible;opacity:0';
    svg.innerHTML = `<defs><filter id="${fid}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${S.glowBlur}"/></filter></defs><g filter="url(#${fid})" opacity=".7"></g><g></g>`;
    btn.appendChild(svg);
    const [glowG, coreG] = svg.querySelectorAll('g');
    let core = [], glow = [];
    function build() {
      const w = btn.offsetWidth, h = btn.offsetHeight, r = radius ?? h / 2, p = S.pad;
      svg.setAttribute('width', w + 2 * p); svg.setAttribute('height', h + 2 * p);
      svg.setAttribute('viewBox', `${-p} ${-p} ${w + 2 * p} ${h + 2 * p}`);
      svg.style.left = -p + 'px'; svg.style.top = -p + 'px';
      const d = `M${w} ${h / 2} ${lap(w, h, r)} ${lap(w, h, r)}`;   // 두 바퀴: 시작점을 지나도 끊기지 않게
      const mk = (g, width) => { g.innerHTML = ''; return Array.from({ length: S.segments }, (_, k) => {
        const el = document.createElementNS(NS, 'path');
        el.setAttribute('d', d); el.setAttribute('pathLength', '2'); el.setAttribute('fill', 'none'); el.setAttribute('stroke', color);
        el.setAttribute('stroke-width', width); el.setAttribute('stroke-linecap', k === 0 ? 'round' : 'butt'); g.appendChild(el); return el; }); };
      core = mk(coreG, S.lineWidth); glow = mk(glowG, S.glowWidth);
    }
    build();
    if (window.ResizeObserver) new ResizeObserver(build).observe(btn);

    /** head < 0 이거나 alpha 0이면 숨겨요 */
    function render(head, alpha) {
      const vis = head >= 0 && alpha > 0;
      svg.style.opacity = vis ? alpha : 0;
      if (!vis) return;
      const P = 1 + (head % 1), L = Math.min(S.length, head), N = S.segments;
      for (let k = 0; k < N; k++) {
        const b = P - L * (k + 1) / N, seg = L / N + .002, op = Math.pow(1 - k / N, 1.6);
        for (const [arr, o] of [[core, 1], [glow, .9]]) {
          const el = arr[k]; el.setAttribute('stroke-dasharray', `${seg} ${2 - seg}`); el.setAttribute('stroke-dashoffset', -b); el.setAttribute('stroke-opacity', op * o);
        }
      }
    }
    return { render, hide: () => (svg.style.opacity = 0), rebuild: build };
  }

  return { SPEC, frame, attach, easing: { decelerate, standard } };
})();
if (typeof module !== 'undefined') module.exports = BorderSweep;

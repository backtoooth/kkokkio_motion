const { chromium } = require('playwright');
const fs = require('fs');
const R = '/tmp/claude-0/-home-user/22beeccb-4b2b-5cc3-80ef-d8a6512a608c/scratchpad/rec7';
const D = '/home/user/kkokkio_motion/day-flow/prototype-v7/';
const only = process.argv[2];
const VW = 1300, VH = 960;
const MT = { svg: 'image/svg+xml', png: 'image/png', jpg: 'image/jpeg', js: 'text/javascript', wasm: 'application/wasm', ttf: 'font/ttf', otf: 'font/otf' };
async function run(name, steps) {
  if (only && !only.split(',').includes(name)) return;
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: VW, height: VH }, recordVideo: { dir: R + '/raw/' + name, size: { width: VW, height: VH } } });
  const t0 = Date.now();
  const p = await ctx.newPage();
  await p.route(/localhost:8766\/(?!index\.html)/, (r) => { const f = D + decodeURIComponent(new URL(r.request().url()).pathname.slice(1)); if (!fs.existsSync(f)) return r.fulfill({ status: 404, body: '' }); r.fulfill({ body: fs.readFileSync(f), contentType: MT[f.split('.').pop()] || 'application/octet-stream' }); });
  await p.route('http://localhost:8766/index.html', (r) => r.fulfill({ body: '<!doctype html><meta charset="utf-8">' + fs.readFileSync(D + 'index.html', 'utf8'), contentType: 'text/html; charset=utf-8' }));
  const errs = []; p.on('pageerror', (e) => errs.push(e.message));
  await p.goto('http://localhost:8766/index.html');
  await p.waitForTimeout(2500);
  const box = await (await p.$('#phone')).boundingBox();
  const marks = {}; const T = () => (Date.now() - t0) / 1000;
  const mark = (k) => { marks[k] = T(); };
  const w = (ms) => p.waitForTimeout(ms);
  const click = async (sel) => { await p.click(sel, { force: true }); };
  const st = () => p.evaluate(() => state + (busy ? '*' : ''));
  const until = async (s, t = 12000) => { const a = Date.now(); while (Date.now() - a < t) { if ((await st()) === s) return; await w(80); } console.log(name, 'TIMEOUT', s, await st()); };
  const press = async (sel, hold = 320) => { const g = await (await p.$(sel)).boundingBox(); await p.mouse.move(g.x + g.width / 2, g.y + g.height / 2); await p.mouse.down(); await w(hold); await p.mouse.up(); };
  const drag = async () => { const m = await (await p.$('#mascotBtn')).boundingBox(); const cx = m.x + m.width / 2, cy = m.y + m.height / 2; await p.mouse.move(cx, cy); await p.mouse.down(); for (let i = 0; i <= 30; i++) { const a = i / 30 * Math.PI * 2; await p.mouse.move(cx - 120 * Math.cos(a), cy + 140 + 60 * Math.sin(a)); await w(60); } await w(400); await p.mouse.up(); };
  await steps({ p, mark, w, click, until, press, drag, box });
  mark('end');
  await ctx.close(); await b.close();
  const vid = fs.readdirSync(R + '/raw/' + name).filter((f) => f.endsWith('.webm'))[0];
  fs.writeFileSync(R + '/raw/' + name + '.json', JSON.stringify({ video: R + '/raw/' + name + '/' + vid, box, marks, errs }));
  console.log(name, JSON.stringify(marks), errs);
}
const chr = async ({ mark, w, click, drag }, k) => { mark(k); await w(2600); mark(k + 't'); await click('#mascotBtn'); await w(2400); await click('#mascotBtn'); await w(2400); mark(k + 'd'); await drag(); await w(1600); mark(k + 'e'); };
(async () => {
  // 기본 성공 흐름
  await run('main', async (c) => { const { mark, w, click, until, press, p } = c;
    await w(1500);
    mark('A'); await click('#goAlarm'); await until('sysalarm'); await w(1600);
    mark('S'); await click('#sysStop'); await until('splash'); await w(4600);
    mark('G'); await click('#msGo'); await until('guide'); mark('G1'); await until('camera', 9000); await w(1400);
    mark('Q'); await press('#soundBtn'); await w(2000); mark('Q2'); await press('#soundBtn'); await w(1800);
    mark('Sh'); await click('#shutter'); await until('upload'); await w(1600);
    mark('R'); await click('#retake'); await until('camera'); await w(1200);
    mark('Sh2'); await click('#shutter'); await until('upload'); await w(1400);
    mark('C'); await click('#certify'); await until('popup', 9000); await w(1800);
    mark('O'); await click('#popOk'); await until('success', 9000); await w(4500);
    mark('M'); await click('#goMidnight'); await until('home', 12000); await w(2000);
  });
  // 미루기 · 카메라 닫기 · 배너
  await run('snz', async ({ mark, w, click, until }) => {
    await click('#goAlarm'); await until('sysalarm'); await w(600); await click('#sysStop'); await until('splash'); await w(2400);
    mark('Z'); await click('#msSnooze'); await until('snooze'); await w(3000);
    mark('E'); await click('#goSnzEnd'); await until('sysalarm'); await w(1600);
    mark('S2'); await click('#sysStop'); await until('splash'); await w(2400);
    mark('Z2'); await click('#msSnooze'); await until('snooze'); await w(2200);
    mark('Go'); await click('#snzGo'); await until('guide'); await w(1500);
    mark('K'); await click('#flow'); await until('camera'); await w(1500);
    mark('X'); await click('#camClose'); await until('wake'); await w(5000);
    mark('B'); await click('#photoBtn'); await until('camera'); await w(2200);
  });
  for (const [n, left] of [['snzlast', '240'], ['snzskip', '180']]) {
    await run(n, async ({ mark, w, click, until }) => {
      await click('#goAlarm'); await until('sysalarm'); await w(600); await click('#sysStop'); await until('splash'); await w(1500);
      await click(`[data-left="${left}"]`); await w(300);
      mark('Z'); await click('#msSnooze'); await until('snooze'); await w(4000);
    });
  }
  // 알람 끄기 · 켜기
  await run('off', async ({ mark, w, until, press }) => {
    await w(1200);
    mark('G1'); await press('#groupTitle'); await until('off', 8000); await w(3000);
    mark('G2'); await press('#groupTitle'); await until('home', 8000); await w(2500);
  });
  // 알림 권한
  await run('perm', async ({ mark, w, click, until }) => {
    await w(1000);
    mark('P'); await click('#goPerm'); await until('perm', 9000); await w(3200);
    mark('H'); await click('#helpClose'); await w(4800);
    mark('I'); await click('#permIcon'); await w(2600);
    mark('Y'); await click('#goPerm'); await until('home', 12000); await w(2500);
  });
  // 카메라 권한 없음
  await run('cam', async ({ mark, w, click, until }) => {
    await click('#tglCam'); await click('#goAlarm'); await until('sysalarm'); await w(600); await click('#sysStop'); await until('splash'); await w(1500);
    mark('G'); await click('#msGo'); await until('camperm', 9000); await w(2200);
    mark('N'); await click('#dlgNo'); await until('wake', 8000); await w(2500);
    mark('B'); await click('#photoBtn'); await until('camperm', 9000); await w(2000);
    mark('Y'); await click('#dlgYes'); await until('camera', 12000); await w(2200);
  });
  // 시간 초과 (인증시간 홈 · 촬영 위)
  await run('timeout', async ({ mark, w, click, until }) => {
    await click('#goAlarm'); await until('sysalarm'); await w(600); await click('#sysStop'); await until('splash'); await w(1200);
    await click('#msGo'); await until('camera', 9000); await w(800); await click('#camClose'); await until('wake'); await w(2500);
    mark('T'); await click('#goTimeout'); await until('timeout', 9000); await w(3500);
    mark('F'); await click('#failOk'); await until('fail', 9000); await w(6000);
  });
  await run('timeoutcam', async ({ mark, w, click, until }) => {
    await click('#goAlarm'); await until('sysalarm'); await w(600); await click('#sysStop'); await until('splash'); await w(1200);
    await click('#msGo'); await until('camera', 9000); await w(1500);
    mark('T'); await click('#goTimeout'); await until('timeout', 9000); await w(3000);
    mark('F'); await click('#failOk'); await until('fail', 9000); await w(3500);
  });
  // 캐릭터 5상태
  await run('chars', async (c) => { const { mark, w, click, until, press } = c;
    await w(800); await chr(c, 'C1');
    await press('#groupTitle'); await until('off', 8000); await w(2000); await chr(c, 'C2');
    await press('#groupTitle'); await until('home', 8000); await w(800);
    await click('#goAlarm'); await until('sysalarm'); await w(400); await c.p.evaluate(() => { }); 
    await click('#sysStop'); await until('splash'); await w(1200); await click('#msGo'); await until('camera', 9000); await w(600); await click('#camClose'); await until('wake'); await w(2200);
    await chr(c, 'C3');
    await click('#photoBtn'); await until('camera'); await w(600); await click('#shutter'); await until('upload'); await w(800); await click('#certify'); await until('popup', 9000); await w(1500); await click('#popOk'); await until('success', 9000); await w(2500);
    await chr(c, 'C4');
    await click('#goMidnight'); await until('home', 12000); await w(800);
    await click('#goAlarm'); await until('sysalarm'); await w(400); await click('#sysStop'); await until('splash'); await w(1200); await click('#msGo'); await until('camera', 9000); await w(600); await click('#camClose'); await until('wake'); await w(800);
    await click('#goTimeout'); await until('timeout', 9000); await w(1500); await click('#failOk'); await until('fail', 9000); await w(2500);
    await chr(c, 'C5');
  });
})();

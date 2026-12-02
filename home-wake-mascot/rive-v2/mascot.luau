-- HOME-05-001 기상 홈(인증시간) 꼬끼 엔진 (웹 프로토타입 createWakeMascot / WAKE_MASCOT_CONFIG를 그대로 옮긴 것)
-- 대기: 2.8초 주기로 들이마심 → "꼬끼오!" 외치기(부리·고개·날개 퍼덕) → 발 번갈아 구르기
-- 터치(v2): 탭 → 반응 + 대사 바뀜만. 길게 누르기·연타는 없어요. 시선은 캐릭터를 누른 채 끌 때만 따라가요
-- 앱: cheer 트리거 → 날개 번쩍 응원 (사진 찍기 버튼), left 문자열 → 대사의 {left}
-- 앱 연결(v2.1): tapped 트리거 → 앱 (사용자 탭으로 폴짝이 시작될 때 한 번, 끌기는 제외)
--               tap 트리거 ← 앱 (탭과 같은 반응을 한 번, tapped는 보내지 않음)
--               hopScale ← 앱 (폴짝 높이 배율, 기본 1, 동작 줄이기면 0.35)
--               대사는 앱이 line1·line2로 정해요. 바뀌면 말풍선이 0.86 → 1.06 → 1, 투명도 0.6 → 1 (bubbleOpacity)

local TAU = math.pi * 2

local C = {
    -- 피벗 (viewBox 72×110 좌표, 웹과 같음)
    body = { x = 36, y = 99 },
    head = { x = 36, y = 84 },
    beak = { x = 38.5, y = 55 },
    wattle = { x = 36.6, y = 72.4 },
    comb = { x = 34, y = 25 },
    armL = { x = 23, y = 83.5 },
    armR = { x = 49, y = 83.5 },
    footL = { x = 28, y = 97 },
    footR = { x = 44, y = 97 },
    eyeY = 52.4, eyeCX = 36,
    -- 깨우기 주기 (위상 0~1)
    crowPeriod = 2.8, inhaleA = 0, inhaleB = 0.28, shoutA = 0.25, shoutB = 0.68,
    crowStretch = 0.045, crowSquash = 0.03, headLift = 1.5,
    shakeDeg = 4, shakeHz = 7, beakOpen = 0.1, beakInhale = 0.06, beakFlutterHz = 12,
    armRaise = 14, armFlap = 18, armFlapHz = 6, browLift = 1.8,
    stompL = 0.72, stompR = 0.84, stompLen = 0.1, stompLift = 2.5, stompTilt = 1.5,
    swayPeriod = 5.6, swayDeg = 1,
    leanDeg = 2.5, leanRange = 250, leanSmooth = 6,
    combK = 160, combD = 7, combFollow = 0.9, combShout = 120, combTakeoff = 140, combLand = -180,
    watK = 55, watD = 2.6, watShout = 160, watTakeoff = -160, watLand = 220,
    armK = 260, armD = 13, armUp = 30, armTuck = -12, armLand = -200, armCheer = 38,
    flapDur = 0.6, flapHz = 10, flapDeg = 26, flapLong = 1.1,
    sqK = 420, sqD = 16, sqLand = -2.4,
    hopV = 230, gravity = 1500, anticipation = 0.09, antKick = -1.8, stretch = 0.07,
    blinkMin = 2.2, blinkMax = 5.0, blinkDur = 0.14, blinkDouble = 0.25,
    gazeMax = 1.6, gazeRange = 140, gazeSmooth = 16, gazeIdleAfter = 2.5, glanceMin = 1.6, glanceMax = 4,
    dragThreshold = 8,   -- 누른 채 이만큼 움직이면 탭이 아니라 끌기
    popDur = 0.30,       -- 말풍선 튀어나옴: 토큰 medium1
    blushDecay = 1.2, cheerDur = 1.2, pauseAfterCheer = 1.6,
    pulseDur = 0.42,   -- 말풍선 들썩: 토큰 medium2
}

type Line = { a: string, b: string }
-- a = 빨간 굵은 첫 줄, b = 둘째 줄. {left}는 ViewModel left(남은 인증 시간)로 바뀌어요
local LINE_CHEER: Line = { a = '좋아, 찰칵!', b = '오늘 미션 성공하자꼬' }

type Brain = {
    tappedP: PropertyTrigger?, hopScaleP: Property<number>?, bubbleOpP: Property<number>?,
    seen1: string, seen2: string, primed: boolean, hopK: number,
    nodes: { [string]: NodeData },
    line1: Property<string>?,
    line2: Property<string>?,
    leftP: Property<string>?,
    blushP: Property<number>?,
    lookXP: Property<number>?,
    lookYP: Property<number>?,
    lookOnP: Property<boolean>?,
    idleP: Property<number>?,
    speedP: Property<number>?,
    crowedP: PropertyTrigger?,
    t: number, cycleT: number, lastPh: number, pause: number,
    y: number, vy: number, air: boolean, jumpIn: number, jumpV: number,
    sq: number, vsq: number,
    comb: number, vComb: number,
    wat: number, vWat: number,
    arm: number, vArm: number,
    lean: number, gx: number, gy: number,
    glanceIn: number, glanceX: number, glanceY: number,
    blinkIn: number, blinkT: number,
    flap: number, flapLen: number, burst: number, cheer: number, blush: number,
    hasPointer: boolean, px: number, py: number, pointerAt: number,
    pressing: boolean, pressAt: number, pressX: number, pressY: number, dragged: boolean,
    popT: number, pulseT: number,
}

local function rand(a: number, b: number): number
    return a + math.random() * (b - a)
end

local function clamp(v: number, a: number, b: number): number
    if v < a then return a end
    if v > b then return b end
    return v
end

-- 폴짝 높이 배율 (앱이 hopScale로 넘겨줘요). 높이는 속도의 제곱에 비례해서 속도에는 √배율을 곱해요
local function hopScale(self: Brain): number
    local p = self.hopScaleP
    if p == nil then return 1 end
    return clamp(p.value, 0, 2)
end

-- cubic-bezier 이징 (모션 토큰 overshoot = .3, 1.45, .5, 1). x(진행률)에 맞는 t를 뉴턴법으로 찾아요
local function bezier(x1: number, y1: number, x2: number, y2: number, x: number): number
    local t = x
    for _ = 1, 8 do
        local cx = 3 * x1 * t * (1 - t) ^ 2 + 3 * x2 * t * t * (1 - t) + t ^ 3 - x
        local dx = 3 * x1 * (1 - t) ^ 2 + 6 * (x2 - x1) * t * (1 - t) + 3 * (1 - x2) * t * t
        if math.abs(cx) < 1e-5 or math.abs(dx) < 1e-6 then break end
        t = clamp(t - cx / dx, 0, 1)
    end
    return 3 * y1 * t * (1 - t) ^ 2 + 3 * y2 * t * t * (1 - t) + t ^ 3
end

-- 구간 [a, b] 안에서 0 → 1 → 0
local function bump(x: number, a: number, b: number): number
    if x > a and x < b then return math.sin(math.pi * (x - a) / (b - a)) end
    return 0
end

-- 감쇠 스프링 (semi-implicit Euler, 2 substeps) — 웹과 같은 식
local function spring(x: number, v: number, target: number, k: number, d: number, dt: number): (number, number)
    local h = dt / 2
    for _ = 1, 2 do
        v += (-k * (x - target) - d * v) * h
        x += v * h
    end
    return x, v
end

-- 피벗(px, py) 기준으로 회전·크기를 주고 (tx, ty)만큼 옮겨요. Rive 노드는 T·R·S 순서라 위치로 보정해요
local function place(n: NodeData?, px: number, py: number, rot: number, sx: number, sy: number, tx: number, ty: number)
    if n == nil then return end
    local c, s = math.cos(rot), math.sin(rot)
    local qx, qy = sx * px, sy * py
    n.x = tx + px - (c * qx - s * qy)
    n.y = ty + py - (s * qx + c * qy)
    n.rotation = rot
    n.scaleX = sx
    n.scaleY = sy
end

local function fill(self: Brain, text: string): string
    local lp = self.leftP
    local left = if lp then lp.value else ''
    local out = string.gsub(text, '{left}', left)
    return out
end

-- cheer 대사만 스크립트가 써요. 말풍선 팝은 대사 바뀜 감지가 맡아요
local function say(self: Brain, line: Line)
    local l1, l2 = self.line1, self.line2
    if l1 then l1.value = fill(self, line.a) end
    if l2 then l2.value = fill(self, line.b) end
end

-- 외치기 시작: 볏·육수 출렁 + 말풍선 들썩 + crowed 트리거 (앱에서 소리·햅틱)
local function crowed(self: Brain)
    self.vComb += C.combShout
    self.vWat += C.watShout
    self.pulseT = 0
    local tr = self.crowedP
    if tr then tr:fire() end
end

local function hop(self: Brain, v: number)
    if self.air or self.jumpIn >= 0 then
        self.vComb += 60
        self.vWat += 80
        self.flap = math.max(self.flap, 0.3)
        return
    end
    local k = hopScale(self)
    self.hopK = k
    self.vsq += C.antKick * k
    self.jumpIn = C.anticipation
    self.jumpV = v * math.sqrt(k)
end

local function flap(self: Brain, len: number)
    self.flap = len
    self.flapLen = len
end

local function shout(self: Brain, len: number)
    self.burst = len
    crowed(self)
end


-- 탭 반응: 폴짝 + 날개 퍼덕 + 짧게 외치기(crowed) + 볼 빨개짐. 이미 뛰는 중이면 볏·육수만 출렁이고 false
local function react(self: Brain): boolean
    if self.air or self.jumpIn >= 0 then
        hop(self, C.hopV)
        return false
    end
    hop(self, C.hopV)
    flap(self, C.flapDur)
    shout(self, 0.5)
    self.blush = 1
    return true
end

-- 사용자가 탭했을 때: 폴짝이 시작되면 앱에 tapped를 한 번 보내요 (앱이 다음 대사로 바꿔요)
local function userTap(self: Brain)
    if react(self) then
        local tr = self.tappedP
        if tr then tr:fire() end
    end
end

local function cheer(self: Brain)
    self.cheer = C.cheerDur
    self.pause = C.pauseAfterCheer
    self.blush = 1
    hop(self, C.hopV)
    say(self, LINE_CHEER)
end


local function insideMascot(self: Brain, x: number, y: number): boolean
    local slot = self.nodes['mascotSlot']
    if slot == nil then return false end
    local mn, mx = slot:worldBounds()
    -- 누르기 쉬운 영역: 캐릭터 상자보다 8씩 넓게
    return x >= mn.x - 8 and x <= mx.x + 8 and y >= mn.y - 8 and y <= mx.y + 8
end

local NAMES = { 'lift', 'body', 'foot-l', 'foot-r', 'arm-l', 'arm-r', 'head', 'face', 'eyes', 'eye-arc',
    'brow', 'beak', 'wattle', 'comb', 'bubble', 'mascotSlot' }

function init(self: Brain, context: Context): boolean
    local ab = context:artboard()
    if ab then
        for _, name in NAMES do
            local n = ab:node(name)
            if n then
                self.nodes[name] = n
            else
                print('mascot: node not found ' .. name)
            end
        end
    end
    local vm = context:viewModel()
    if vm == nil then
        return true
    end
    self.line1 = vm:getString('line1')
    self.line2 = vm:getString('line2')
    self.leftP = vm:getString('left')
    self.blushP = vm:getNumber('blush')
    self.lookXP = vm:getNumber('lookX')
    self.lookYP = vm:getNumber('lookY')
    self.lookOnP = vm:getBoolean('lookActive')
    self.idleP = vm:getNumber('idle')
    self.speedP = vm:getNumber('speed')
    self.tappedP = vm:getTrigger('tapped')
    self.hopScaleP = vm:getNumber('hopScale')
    self.bubbleOpP = vm:getNumber('bubbleOpacity')
    local tp = vm:getTrigger('tap')
    if tp then
        tp:addListener(function()
            react(self)
        end)
    end
    self.crowedP = vm:getTrigger('crowed')
    local ch = vm:getTrigger('cheer')
    if ch then
        ch:addListener(function()
            cheer(self)
        end)
    end
    return true
end

function advance(self: Brain, seconds: number): boolean
    local sp = if self.speedP then self.speedP.value else 1
    local dt = math.min(seconds, 1 / 30) * sp
    self.t += dt
    local t = self.t
    local A = if self.idleP then self.idleP.value else 1


    -- 깨우기 주기 (응원 중엔 쉼)
    self.pause = math.max(0, self.pause - dt)
    local loopOn = A > 0 and self.pause <= 0
    if loopOn then self.cycleT += dt end
    local ph = (self.cycleT % C.crowPeriod) / C.crowPeriod
    if loopOn and self.lastPh < C.shoutA and ph >= C.shoutA then crowed(self) end
    self.lastPh = ph
    local L = if loopOn then A else 0
    self.burst = math.max(0, self.burst - dt)
    local inhale = bump(ph, C.inhaleA, C.inhaleB) * L
    local shoutEnv = math.max(bump(ph, C.shoutA, C.shoutB) * L, if self.burst > 0 then math.min(1, self.burst * 4) else 0)
    local stompL = bump(ph, C.stompL, C.stompL + C.stompLen) * L
    local stompR = bump(ph, C.stompR, C.stompR + C.stompLen) * L

    -- 시선: 캐릭터를 누른 채 끌 때만, 또는 앱이 넘겨준 화면 좌표 (앱도 누르고 있을 때만 lookActive를 켜요)
    local live = false
    local ptx, pty = self.px, self.py
    local lookOn = self.lookOnP
    if lookOn and lookOn.value and self.lookXP and self.lookYP then
        live = true
        ptx = (self.lookXP :: Property<number>).value
        pty = (self.lookYP :: Property<number>).value
    elseif self.pressing and self.hasPointer then
        live = true
    end
    local dx, dy = 0, 0
    if live then
        local slot = self.nodes['mascotSlot']
        local ox, oy = 0, 0
        if slot then
            local mn = slot:worldBounds()
            ox, oy = mn.x, mn.y
        end
        dx = ptx - (ox + C.eyeCX)
        dy = pty - (oy + C.eyeY)
    end

    -- 몸 회전: 흔들림 + 기울기 + 발 구를 때 기우뚱
    local leanTarget = if live then clamp(dx / C.leanRange, -1, 1) * C.leanDeg else 0
    self.lean += (leanTarget - self.lean) * math.min(1, dt * C.leanSmooth)
    local rot = math.sin(t * TAU / C.swayPeriod) * C.swayDeg * A + self.lean + (stompR - stompL) * C.stompTilt

    -- 고개: 들이마실 때 들고, 외칠 때 좌우로 흔듦
    local headRot = shoutEnv * math.sin(t * TAU * C.shakeHz) * C.shakeDeg
    local headY = -inhale * C.headLift + shoutEnv * 0.8

    -- 점프
    if self.jumpIn >= 0 then
        self.jumpIn -= dt
        if self.jumpIn < 0 then
            self.vy = -self.jumpV
            self.air = true
            self.vComb += C.combTakeoff
            self.vWat += C.watTakeoff
        end
    end
    if self.air then
        self.vy += C.gravity * dt
        self.y += self.vy * dt
        if self.y >= 0 then
            self.y = 0
            self.vy = 0
            self.air = false
            self.vsq += C.sqLand * self.hopK
            self.vComb += C.combLand
            self.vWat += C.watLand
            self.vArm += C.armLand
        end
    end

    -- 스쿼시
    self.sq, self.vsq = spring(self.sq, self.vsq, 0, C.sqK, C.sqD, dt)
    local stretch = if self.air then clamp(-self.vy / C.hopV, -1, 1) * C.stretch else 0
    local sy = 1 + inhale * C.crowStretch - shoutEnv * C.crowSquash + self.sq + stretch
    local sx = 1 - inhale * C.crowStretch * 0.6 + shoutEnv * C.crowSquash * 0.6 - self.sq * 0.6 - stretch * 0.5

    -- 볏·육수
    self.comb, self.vComb = spring(self.comb, self.vComb, -(rot + headRot) * C.combFollow, C.combK, C.combD, dt)
    self.wat, self.vWat = spring(self.wat, self.vWat, -(rot + headRot), C.watK, C.watD, dt)

    -- 날개: 스프링(점프·응원) + 외칠 때 퍼덕 + 탭 퍼덕
    self.cheer = math.max(0, self.cheer - dt)
    local armTarget = 0
    if self.jumpIn >= 0 then armTarget = C.armTuck end
    if self.air then armTarget = C.armUp end
    if self.cheer > 0 then armTarget = C.armCheer end
    self.arm, self.vArm = spring(self.arm, self.vArm, armTarget, C.armK, C.armD, dt)
    self.flap = math.max(0, self.flap - dt)
    local flapEnv = if self.flap > 0 then math.sin(math.pi * (self.flap / self.flapLen)) else 0
    local arm = self.arm
        + inhale * C.armRaise
        + shoutEnv * (C.armRaise + C.armFlap * math.sin(t * TAU * C.armFlapHz)) * (if self.cheer > 0 then 0 else 1)
        + flapEnv * C.flapDeg * math.sin(t * TAU * C.flapHz)

    -- 부리: 들이마실 때 오므리고, 외칠 때 크게 + 떨림
    local beakS = 1 - inhale * C.beakInhale + shoutEnv * (C.beakOpen + 0.03 * math.sin(t * TAU * C.beakFlutterHz))

    -- 깜빡임 (외치는 중엔 눈을 부릅떠요)
    local lid = 1
    if self.blinkT >= 0 then
        self.blinkT += dt
        local p = self.blinkT / C.blinkDur
        if p >= 1 then
            self.blinkT = -1
            self.blinkIn = if math.random() < C.blinkDouble then 0.12 else rand(C.blinkMin, C.blinkMax)
        else
            lid = 1 - 0.92 * math.sin(math.pi * p)
        end
    else
        self.blinkIn -= dt
        if self.blinkIn <= 0 and shoutEnv < 0.2 then self.blinkT = 0 end
    end

    -- 시선
    local gtx, gty = 0, 0
    if live then
        local d = math.sqrt(dx * dx + dy * dy)
        if d < 0.001 then d = 1 end
        local m = math.min(1, d / C.gazeRange) * C.gazeMax
        gtx = dx / d * m
        gty = dy / d * m * 0.7
    else
        self.glanceIn -= dt
        if self.glanceIn <= 0 then
            local r = math.random()
            if r < 0.4 then
                self.glanceX, self.glanceY = 0, 0
            elseif r < 0.7 then
                self.glanceX, self.glanceY = -C.gazeMax * 0.9, -0.5
            else
                self.glanceX, self.glanceY = rand(-1, 1) * C.gazeMax, rand(-0.6, 0.8)
            end
            self.glanceIn = rand(C.glanceMin, C.glanceMax)
        end
        gtx, gty = self.glanceX, self.glanceY
    end
    local gk = math.min(1, dt * C.gazeSmooth)
    self.gx += (gtx - self.gx) * gk
    self.gy += (gty - self.gy) * gk
    self.blush = math.max(0, self.blush - dt * C.blushDecay)

    -- 대사가 바뀌면(앱이 line1·line2를 바꾸면) 말풍선이 처음부터 다시 톡 튀어요. 첫 프레임 값은 기준으로만 잡아요
    local l1p, l2p = self.line1, self.line2
    local s1 = if l1p then l1p.value else ''
    local s2 = if l2p then l2p.value else ''
    if s1 ~= self.seen1 or s2 ~= self.seen2 then
        self.seen1, self.seen2 = s1, s2
        if self.primed then
            self.popT = 0
        end
    end
    self.primed = true

    -- 말풍선: 대사가 바뀌면 0.86 → 1.06 @60% → 1 (medium1 300ms · overshoot), 외칠 때 1 → 1.04 @35% → 1 들썩 (medium2 420ms · overshoot)
    local bubbleS = 1
    local bubbleA = 1
    if self.popT >= 0 then
        self.popT += dt
        local p = self.popT / C.popDur
        if p >= 1 then
            self.popT = -1
        else
            local e = bezier(0.3, 1.45, 0.5, 1, p)
            bubbleA = 0.6 + 0.4 * clamp(e, 0, 1)
            if e < 0.6 then
                bubbleS = 0.86 + (1.06 - 0.86) * (e / 0.6)
            else
                bubbleS = 1.06 + (1 - 1.06) * ((e - 0.6) / 0.4)
            end
        end
    elseif self.pulseT >= 0 then
        self.pulseT += dt
        local p = self.pulseT / C.pulseDur
        if p >= 1 then
            self.pulseT = -1
        else
            local e = bezier(0.3, 1.45, 0.5, 1, p)
            if e < 0.35 then
                bubbleS = 1 + 0.04 * (e / 0.35)
            else
                bubbleS = 1.04 - 0.04 * ((e - 0.35) / 0.65)
            end
        end
    end

    -- 적용
    local R = math.rad
    local N = self.nodes
    place(N['lift'], 0, 0, 0, 1, 1, 0, self.y)
    place(N['body'], C.body.x, C.body.y, R(rot), sx, sy, 0, 0)
    place(N['head'], C.head.x, C.head.y, R(headRot), 1, 1, 0, headY)
    place(N['face'], C.head.x, C.head.y, R(headRot), 1, 1, 0, headY)
    place(N['arm-l'], C.armL.x, C.armL.y, R(arm), 1, 1, 0, 0)
    place(N['arm-r'], C.armR.x, C.armR.y, R(-arm), 1, 1, 0, 0)
    local airFoot = if self.air then -1.2 else 0
    place(N['foot-l'], C.footL.x, C.footL.y, R(-stompL * 8), 1, 1, 0, -stompL * C.stompLift + airFoot)
    place(N['foot-r'], C.footR.x, C.footR.y, R(stompR * 8), 1, 1, 0, -stompR * C.stompLift + airFoot)
    place(N['beak'], C.beak.x, C.beak.y, 0, 1 + (beakS - 1) * 0.4, beakS, 0, 0)
    place(N['wattle'], C.wattle.x, C.wattle.y, R(self.wat), 1, 1, 0, 0)
    place(N['comb'], C.comb.x, C.comb.y, R(self.comb), 1, 1, 0, 0)
    place(N['brow'], 0, 0, 0, 1, 1, 0, -(inhale * 0.6 + shoutEnv) * C.browLift)
    place(N['eyes'], C.eyeCX, C.eyeY, 0, 1, lid, self.gx, self.gy)
    place(N['eye-arc'], C.eyeCX, C.eyeY, 0, 1, lid, self.gx, self.gy)
    local bubble = N['bubble']
    if bubble then
        bubble.scaleX = bubbleS
        bubble.scaleY = bubbleS
    end
    local bo = self.bubbleOpP
    if bo then bo.value = bubbleA end
    local bp = self.blushP
    if bp then bp.value = 0.5 + 0.5 * math.max(self.blush, shoutEnv * 0.6) end
    return true
end

function pointerDown(self: Brain, event: PointerEvent)
    local p = event.position
    if insideMascot(self, p.x, p.y) then
        self.pressing = true
        self.pressAt = self.t
        self.pressX, self.pressY = p.x, p.y
        self.dragged = false
        self.hasPointer = true
        self.px, self.py = p.x, p.y
        self.pointerAt = self.t
        event:hit()
    end
end

-- 떼면: 끌지 않았으면 탭. 끌었으면 시선만 따라본 거라 탭이 아니에요
function pointerUp(self: Brain, event: PointerEvent)
    if self.pressing then
        self.pressing = false
        self.hasPointer = false
        if not self.dragged then userTap(self) end
        event:hit()
    end
end

-- 누른 채 움직일 때만 시선이 손가락을 따라가요 (C.dragThreshold 넘게 움직이면 끌기)
function pointerMove(self: Brain, event: PointerEvent)
    if not self.pressing then return end
    local p = event.position
    local ddx, ddy = p.x - self.pressX, p.y - self.pressY
    if ddx * ddx + ddy * ddy > C.dragThreshold * C.dragThreshold then self.dragged = true end
    self.px, self.py = p.x, p.y
    self.pointerAt = self.t
end

function pointerExit(self: Brain, event: PointerEvent)
    self.hasPointer = false
    self.pressing = false
end

return function(): Node<Brain>
    return {
        nodes = {},
        tappedP = nil, hopScaleP = nil, bubbleOpP = nil,
        seen1 = '', seen2 = '', primed = false, hopK = 1,
        line1 = nil, line2 = nil, leftP = nil, blushP = nil,
        lookXP = nil, lookYP = nil, lookOnP = nil, idleP = nil, speedP = nil, crowedP = nil,
        t = 0, cycleT = 0, lastPh = 0, pause = 0,
        y = 0, vy = 0, air = false, jumpIn = -1, jumpV = 0,
        sq = 0, vsq = 0,
        comb = 0, vComb = 0,
        wat = 0, vWat = 0,
        arm = 0, vArm = 0,
        lean = 0, gx = 0, gy = 0,
        glanceIn = 2, glanceX = 0, glanceY = 0,
        blinkIn = rand(C.blinkMin, C.blinkMax), blinkT = -1,
        flap = 0, flapLen = 0, burst = 0, cheer = 0, blush = 0,
        hasPointer = false, px = 0, py = 0, pointerAt = -99,
        pressing = false, pressAt = 0, pressX = 0, pressY = 0, dragged = false,
        popT = -1, pulseT = -1,
        init = init,
        advance = advance,
        pointerDown = pointerDown,
        pointerUp = pointerUp,
        pointerMove = pointerMove,
        pointerExit = pointerExit,
    }
end

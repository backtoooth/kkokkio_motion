-- HOME-05-001 기상 홈(인증시간) 꼬끼 엔진 (웹 프로토타입 createWakeMascot / WAKE_MASCOT_CONFIG를 그대로 옮긴 것)
-- 대기: 2.8초 주기로 들이마심 → "꼬끼오!" 외치기(부리·고개·날개 퍼덕) → 발 번갈아 구르기
-- 터치: 탭 → 점프 + 퍼덕 + 외치기, 0.45초 이상 누르기 → 웅크림 후 큰 점프, 1.4초 안 4번 → 어지러움
-- 앱: cheer 트리거 → 날개 번쩍 응원 (사진 찍기 버튼), left 문자열 → 대사의 {left}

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
    hopV = 230, hopBig = 300, gravity = 1500, anticipation = 0.09, antKick = -1.8, stretch = 0.07,
    blinkMin = 2.2, blinkMax = 5.0, blinkDur = 0.14, blinkDouble = 0.25,
    gazeMax = 1.6, gazeRange = 140, gazeSmooth = 16, gazeIdleAfter = 2.5, glanceMin = 1.6, glanceMax = 4,
    pressHold = 0.45, crouch = 0.1,
    dizzyTaps = 4, dizzyWindow = 1.4, dizzyDur = 1.1, dizzyDeg = 8, dizzyHz = 6, dizzyFlail = 28,
    blushDecay = 1.2, cheerDur = 1.2, pauseAfterCheer = 1.6, revertAfter = 3.2,
    pulseDur = 0.36,
}

type Line = { a: string, b: string }
-- a = 빨간 굵은 첫 줄, b = 둘째 줄. {left}는 ViewModel left(남은 인증 시간)로 바뀌어요
local LINE_IDLE: Line = { a = '얼른 일어나라꼬!', b = '미션 시간이야' }
local LINES_TAP: { Line } = {
    { a = '{left} 남았다꼬!', b = '얼른 사진 찍으라꼬' },
    { a = '꼬끼오!', b = '눈 좀 떠 보라꼬' },
    { a = '아직 누워 있냐꼬?', b = '이불 밖으로 나오라꼬' },
}
local LINE_LONG: Line = { a = '꼬끼오오오~!', b = '이래도 안 일어나냐꼬?' }
local LINE_DIZZY: Line = { a = '어지럽다꼬…', b = '그래도 일어나라꼬!' }
local LINE_CHEER: Line = { a = '좋아, 찰칵!', b = '오늘 미션 성공하자꼬' }

type Brain = {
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
    flap: number, flapLen: number, burst: number, cheer: number, blush: number, dizzy: number,
    hasPointer: boolean, px: number, py: number, pointerAt: number,
    pressing: boolean, pressAt: number, crouched: boolean,
    taps: { number }, lineIdx: number,
    revertIn: number, popT: number, pulseT: number,
}

local function rand(a: number, b: number): number
    return a + math.random() * (b - a)
end

local function clamp(v: number, a: number, b: number): number
    if v < a then return a end
    if v > b then return b end
    return v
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

local function say(self: Brain, line: Line, sticky: boolean)
    local l1, l2 = self.line1, self.line2
    if l1 then l1.value = fill(self, line.a) end
    if l2 then l2.value = fill(self, line.b) end
    self.popT = 0
    self.revertIn = if sticky then -1 else C.revertAfter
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
    self.vsq += C.antKick
    self.jumpIn = C.anticipation
    self.jumpV = v
end

local function flap(self: Brain, len: number)
    self.flap = len
    self.flapLen = len
end

local function shout(self: Brain, len: number)
    self.burst = len
    crowed(self)
end

local function dizzy(self: Brain)
    self.dizzy = C.dizzyDur
    self.cheer = 0
    self.vWat += 200
    self.vComb += 150
    say(self, LINE_DIZZY, false)
end

local function tap(self: Brain)
    local kept: { number } = {}
    for _, at in self.taps do
        if self.t - at < C.dizzyWindow then table.insert(kept, at) end
    end
    table.insert(kept, self.t)
    self.taps = kept
    if #kept >= C.dizzyTaps then
        self.taps = {}
        dizzy(self)
        return
    end
    hop(self, C.hopV)
    flap(self, C.flapDur)
    shout(self, 0.5)
    self.blush = 1
    self.lineIdx = (self.lineIdx % #LINES_TAP) + 1
    say(self, LINES_TAP[self.lineIdx], false)
end

local function cheer(self: Brain)
    self.cheer = C.cheerDur
    self.pause = C.pauseAfterCheer
    self.blush = 1
    hop(self, C.hopV)
    say(self, LINE_CHEER, false)
end

local function pressEnd(self: Brain)
    if not self.pressing then return end
    self.pressing = false
    if self.crouched then
        self.crouched = false
        self.blush = 1
        hop(self, C.hopBig)
        flap(self, C.flapLong)
        shout(self, 1.1)
        say(self, LINE_LONG, false)
    else
        tap(self)
    end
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

    -- 길게 누르기 → 웅크림
    if self.pressing and not self.crouched and t - self.pressAt > C.pressHold then
        self.crouched = true
        self.blush = 1
    end

    -- 깨우기 주기 (응원·웅크림·어지러움 중엔 쉼)
    self.pause = math.max(0, self.pause - dt)
    local loopOn = A > 0 and self.pause <= 0 and not self.crouched and self.dizzy <= 0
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

    -- 포인터: 캐릭터 영역 안 움직임, 또는 앱이 넘겨준 화면 좌표
    local live = false
    local ptx, pty = self.px, self.py
    local lookOn = self.lookOnP
    if lookOn and lookOn.value and self.lookXP and self.lookYP then
        live = true
        ptx = (self.lookXP :: Property<number>).value
        pty = (self.lookYP :: Property<number>).value
    elseif self.hasPointer and t - self.pointerAt < C.gazeIdleAfter then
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

    -- 몸 회전: 흔들림 + 기울기 + 발 구를 때 기우뚱 + 어지러움
    local leanTarget = if live then clamp(dx / C.leanRange, -1, 1) * C.leanDeg else 0
    self.lean += (leanTarget - self.lean) * math.min(1, dt * C.leanSmooth)
    local shake = 0
    if self.dizzy > 0 then
        self.dizzy -= dt
        shake = math.sin(t * TAU * C.dizzyHz) * C.dizzyDeg * math.sin(math.pi * clamp(self.dizzy / C.dizzyDur, 0, 1))
    end
    local rot = math.sin(t * TAU / C.swayPeriod) * C.swayDeg * A + self.lean + shake + (stompR - stompL) * C.stompTilt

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
            self.vsq += C.sqLand
            self.vComb += C.combLand
            self.vWat += C.watLand
            self.vArm += C.armLand
        end
    end

    -- 스쿼시
    self.sq, self.vsq = spring(self.sq, self.vsq, if self.crouched then -C.crouch else 0, C.sqK, C.sqD, dt)
    local stretch = if self.air then clamp(-self.vy / C.hopV, -1, 1) * C.stretch else 0
    local sy = 1 + inhale * C.crowStretch - shoutEnv * C.crowSquash + self.sq + stretch
    local sx = 1 - inhale * C.crowStretch * 0.6 + shoutEnv * C.crowSquash * 0.6 - self.sq * 0.6 - stretch * 0.5

    -- 볏·육수
    self.comb, self.vComb = spring(self.comb, self.vComb, -(rot + headRot) * C.combFollow, C.combK, C.combD, dt)
    self.wat, self.vWat = spring(self.wat, self.vWat, -(rot + headRot), C.watK, C.watD, dt)

    -- 날개: 스프링(점프·웅크림·응원) + 외칠 때 퍼덕 + 탭 퍼덕
    self.cheer = math.max(0, self.cheer - dt)
    local armTarget = 0
    if self.jumpIn >= 0 or self.crouched then armTarget = C.armTuck end
    if self.air then armTarget = C.armUp end
    if self.cheer > 0 then armTarget = C.armCheer end
    self.arm, self.vArm = spring(self.arm, self.vArm, armTarget, C.armK, C.armD, dt)
    self.flap = math.max(0, self.flap - dt)
    local flapEnv = if self.flap > 0 then math.sin(math.pi * (self.flap / self.flapLen)) else 0
    local arm = self.arm
        + inhale * C.armRaise
        + shoutEnv * (C.armRaise + C.armFlap * math.sin(t * TAU * C.armFlapHz)) * (if self.cheer > 0 then 0 else 1)
        + flapEnv * C.flapDeg * math.sin(t * TAU * C.flapHz)
    if self.dizzy > 0 then
        arm += math.sin(t * TAU * C.dizzyHz * 1.3) * C.dizzyFlail * math.sin(math.pi * clamp(self.dizzy / C.dizzyDur, 0, 1))
    end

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
    if self.dizzy > 0 then
        gtx = math.cos(t * 14) * C.gazeMax
        gty = math.sin(t * 14) * C.gazeMax * 0.8
    elseif live then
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

    -- 말풍선: 대사가 바뀌면 0.86 → 1.06 → 1 (280ms), 외칠 때 1 → 1.04 → 1.01 → 1 (360ms), 3.2초 뒤 원래 대사
    local bubbleS = 1
    if self.popT >= 0 then
        self.popT += dt
        local p = self.popT / 0.28
        if p >= 1 then
            self.popT = -1
        elseif p < 0.6 then
            local e = 1 - (1 - p / 0.6) ^ 3
            bubbleS = 0.86 + (1.06 - 0.86) * e
        else
            bubbleS = 1.06 + (1 - 1.06) * ((p - 0.6) / 0.4)
        end
    elseif self.pulseT >= 0 then
        self.pulseT += dt
        local p = self.pulseT / C.pulseDur
        if p >= 1 then
            self.pulseT = -1
        elseif p < 0.3 then
            bubbleS = 1 + 0.04 * (p / 0.3)
        elseif p < 0.6 then
            bubbleS = 1.04 - 0.03 * ((p - 0.3) / 0.3)
        else
            bubbleS = 1.01 - 0.01 * ((p - 0.6) / 0.4)
        end
    end
    if self.revertIn > 0 then
        self.revertIn -= dt
        if self.revertIn <= 0 then say(self, LINE_IDLE, true) end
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
    local bp = self.blushP
    if bp then bp.value = 0.5 + 0.5 * math.max(self.blush, shoutEnv * 0.6) end
    return true
end

function pointerDown(self: Brain, event: PointerEvent)
    local p = event.position
    if insideMascot(self, p.x, p.y) then
        self.pressing = true
        self.pressAt = self.t
        event:hit()
    end
end

function pointerUp(self: Brain, event: PointerEvent)
    if self.pressing then
        pressEnd(self)
        event:hit()
    end
end

function pointerMove(self: Brain, event: PointerEvent)
    local p = event.position
    self.hasPointer = true
    self.px, self.py = p.x, p.y
    self.pointerAt = self.t
end

function pointerExit(self: Brain, event: PointerEvent)
    self.hasPointer = false
    if self.pressing then
        self.pressing = false
        self.crouched = false
    end
end

return function(): Node<Brain>
    return {
        nodes = {},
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
        flap = 0, flapLen = 0, burst = 0, cheer = 0, blush = 0, dizzy = 0,
        hasPointer = false, px = 0, py = 0, pointerAt = -99,
        pressing = false, pressAt = 0, crouched = false,
        taps = {}, lineIdx = 0,
        revertIn = -1, popT = -1, pulseT = -1,
        init = init,
        advance = advance,
        pointerDown = pointerDown,
        pointerUp = pointerUp,
        pointerMove = pointerMove,
        pointerExit = pointerExit,
    }
end

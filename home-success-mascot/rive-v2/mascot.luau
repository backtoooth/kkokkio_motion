-- HOME-05-001 기상 인증 완료 홈(성공) 꼬끼 엔진 (웹 프로토타입 createSuccessMascot / SUCCESS_MASCOT_CONFIG를 그대로 옮긴 것)
-- 대기: 1.6초 박자 축하 춤(좌우 흔들기·통통·날개 번갈아), 4박마다 깡충 응원
-- 터치(v2): 탭 → 반응 + 대사 바뀜만. 길게 누르기·연타는 없어요. 시선은 캐릭터를 누른 채 끌 때만 따라가요
-- 앱: cheer 트리거 → 깡충 응원, cheered 트리거 ← 응원할 때마다 (소리·햅틱)
-- 배경 그라데이션은 화면 쪽 일이라 여기엔 없어요 (../src/success-mascot.js createGradientDrift)
-- 앱 연결(v2.1): tapped 트리거 → 앱 (사용자 탭으로 폴짝이 시작될 때 한 번, 끌기는 제외)
--               tap 트리거 ← 앱 (탭과 같은 반응을 한 번, tapped는 보내지 않음)
--               hopScale ← 앱 (폴짝 높이 배율, 기본 1, 동작 줄이기면 0.35)
--               대사는 앱이 line1·line2로 정해요. 바뀌면 말풍선이 0.86 → 1.06 → 1, 투명도 0.6 → 1 (bubbleOpacity)

local TAU = math.pi * 2

local C = {
    -- 피벗 (viewBox 72×110 좌표, 웹과 같음)
    body = { x = 36, y = 99 },
    comb = { x = 34, y = 24.5 },
    wattle = { x = 29.2, y = 67.9 },
    beak = { x = 27.5, y = 62 },
    armL = { x = 17.5, y = 82.5 },
    armR = { x = 54, y = 83 },
    eyeY = 52, eyeCX = 29,
    -- 춤
    period = 1.6, swayDeg = 4, bounce = 2.2, danceSquash = 0.035, armBase = 8, armWave = 12, squint = 0.15, cheerEvery = 4,
    leanDeg = 2.5, leanRange = 250, leanSmooth = 6,
    combK = 160, combD = 7, combFollow = 0.9, combTakeoff = 140, combLand = -180,
    watK = 55, watD = 2.6, watTakeoff = -160, watLand = 220,
    armK = 260, armD = 13, armUp = 70, armTuck = -8, armLand = -260, armCheer = 55,
    flapDur = 0.6, flapHz = 9, flapDeg = 20,
    sqK = 420, sqD = 16, sqLand = -2.4,
    hopV = 230, hopCheer = 170, gravity = 1500, anticipation = 0.09, antKick = -1.8, stretch = 0.07,
    gazeMax = 1.2, gazeRange = 140, gazeSmooth = 12, gazeIdleAfter = 2.5,
    dragThreshold = 8,   -- 누른 채 이만큼 움직이면 탭이 아니라 끌기
    popDur = 0.30,       -- 말풍선 튀어나옴: 토큰 medium1
    blushDecay = 1.2, talkDur = 0.6, pulseDur = 0.42,   -- 말풍선 들썩: 토큰 medium2
}

-- a = 굵은 첫 줄, b = 둘째 줄

type Brain = {
    tappedP: PropertyTrigger?, hopScaleP: Property<number>?, bubbleOpP: Property<number>?,
    seen1: string, seen2: string, primed: boolean, hopK: number,
    nodes: { [string]: NodeData },
    line1: Property<string>?,
    line2: Property<string>?,
    blushP: Property<number>?,
    lookXP: Property<number>?,
    lookYP: Property<number>?,
    lookOnP: Property<boolean>?,
    idleP: Property<number>?,
    speedP: Property<number>?,
    cheeredP: PropertyTrigger?,
    t: number, danceT: number, beat: number,
    y: number, vy: number, air: boolean, jumpIn: number, jumpV: number,
    sq: number, vsq: number,
    comb: number, vComb: number,
    wat: number, vWat: number,
    arm: number, vArm: number, armHold: number,
    lean: number, gx: number, gy: number,
    flap: number, blush: number, talk: number,
    hasPointer: boolean, px: number, py: number, pointerAt: number,
    pressing: boolean, pressAt: number, pressX: number, pressY: number, dragged: boolean,
    popT: number, pulseT: number,
}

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

local function hop(self: Brain, v: number): boolean
    if self.air or self.jumpIn >= 0 then
        self.vComb += 60
        self.vWat += 80
        self.flap = C.flapDur
        return false
    end
    local k = hopScale(self)
    self.hopK = k
    self.vsq += C.antKick * k
    self.jumpIn = C.anticipation
    self.jumpV = v * math.sqrt(k)
    return true
end

-- 깡충 응원: 팔 번쩍 + 말풍선 들썩 + cheered 트리거
local function cheerHop(self: Brain)
    if hop(self, C.hopCheer) then
        self.armHold = 0.5
        self.talk = C.talkDur
        self.pulseT = 0
        local tr = self.cheeredP
        if tr then tr:fire() end
    end
end


-- 탭 반응: 폴짝 + 날개 퍼덕 + 볼 빨개짐. 이미 뛰는 중이면 볏·육수·날개만 흔들리고 false
local function react(self: Brain): boolean
    if not hop(self, C.hopV) then return false end
    self.flap = C.flapDur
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


local function insideMascot(self: Brain, x: number, y: number): boolean
    local slot = self.nodes['mascotSlot']
    if slot == nil then return false end
    local mn, mx = slot:worldBounds()
    -- 누르기 쉬운 영역: 캐릭터 상자보다 8씩 넓게
    return x >= mn.x - 8 and x <= mx.x + 8 and y >= mn.y - 8 and y <= mx.y + 8
end

local NAMES = { 'lift', 'body', 'feet', 'arm-l', 'arm-r', 'comb', 'wattle', 'beak', 'brow', 'eyes', 'bubble', 'mascotSlot' }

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
    self.cheeredP = vm:getTrigger('cheered')
    local ch = vm:getTrigger('cheer')
    if ch then
        ch:addListener(function()
            cheerHop(self)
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


    -- 축하 춤 (동작 줄이기면 쉼)
    local danceOn = A > 0
    if danceOn then self.danceT += dt end
    local L = if danceOn then A else 0
    local ph = self.danceT * TAU / C.period
    local beat = math.floor(self.danceT / C.period)
    if danceOn and beat ~= self.beat then
        self.beat = beat
        if beat % C.cheerEvery == 0 then cheerHop(self) end
    end
    local sw = math.sin(ph)
    local up = math.abs(math.cos(ph)) -- 가운데 지날 때 1
    local danceY = -up * C.bounce * L
    local danceSq = (1 - up) * C.danceSquash * L -- 양 끝에서 살짝 눌림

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
    local leanTarget = if live then clamp(dx / C.leanRange, -1, 1) * C.leanDeg else 0
    self.lean += (leanTarget - self.lean) * math.min(1, dt * C.leanSmooth)
    local rot = sw * C.swayDeg * L + self.lean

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
    self.sq, self.vsq = spring(self.sq, self.vsq, 0, C.sqK, C.sqD, dt)
    local stretch = if self.air then clamp(-self.vy / C.hopV, -1, 1) * C.stretch else 0
    local sy = 1 - danceSq + self.sq + stretch
    local sx = 1 + danceSq * 0.6 - self.sq * 0.6 - stretch * 0.5

    -- 볏·육수
    self.comb, self.vComb = spring(self.comb, self.vComb, -rot * C.combFollow, C.combK, C.combD, dt)
    self.wat, self.vWat = spring(self.wat, self.vWat, -rot, C.watK, C.watD, dt)

    -- 팔: 점프 중엔 번쩍, 깡충 응원 땐 잠깐 유지, 웅크림엔 붙임 + 춤 박자에 번갈아 흔들기
    self.armHold = math.max(0, self.armHold - dt)
    local armTarget = 0
    if self.jumpIn >= 0 then armTarget = C.armTuck end
    if self.air then
        armTarget = C.armUp
    elseif self.armHold > 0 then
        armTarget = C.armCheer
    end
    self.arm, self.vArm = spring(self.arm, self.vArm, armTarget, C.armK, C.armD, dt)
    self.flap = math.max(0, self.flap - dt)
    local flap = if self.flap > 0 then math.sin(math.pi * (self.flap / C.flapDur)) * C.flapDeg * math.sin(t * TAU * C.flapHz) else 0
    local armL = self.arm + (C.armBase + C.armWave * sw) * L + flap
    local armR = self.arm + (C.armBase - C.armWave * sw) * L + flap


    -- 시선 (감은 눈이라 작게)
    local gtx, gty = 0, 0
    if live then
        local d = math.sqrt(dx * dx + dy * dy)
        if d < 0.001 then d = 1 end
        local m = math.min(1, d / C.gazeRange) * C.gazeMax
        gtx = dx / d * m
        gty = dy / d * m * 0.7
    end
    local gk = math.min(1, dt * C.gazeSmooth)
    self.gx += (gtx - self.gx) * gk
    self.gy += (gty - self.gy) * gk
    local squint = 1 - (1 - up) * C.squint * L

    self.blush = math.max(0, self.blush - dt * C.blushDecay)
    self.talk = math.max(0, self.talk - dt)
    local beakS = 1 + (if self.talk > 0 then 0.1 * math.abs(math.sin(self.talk * 22)) else 0)
    local airLift = if self.air then clamp(-self.vy / C.hopV, 0, 1) else 0

    -- 대사가 바뀌면(앱이 line1·line2를 바꾸면) 말풍선이 처음부터 다시 톡 튀어요. 첫 프레임 값은 기준으로만 잡아요
    local l1p, l2p = self.line1, self.line2
    local s1 = if l1p then l1p.value else ''
    local s2 = if l2p then l2p.value else ''
    if s1 ~= self.seen1 or s2 ~= self.seen2 then
        self.seen1, self.seen2 = s1, s2
        if self.primed then
            self.popT = 0
            self.talk = C.talkDur
        end
    end
    self.primed = true

    -- 말풍선: 대사가 바뀌면 0.86 → 1.06 @60% → 1 (medium1 300ms · overshoot), 응원할 때 1 → 1.04 @35% → 1 들썩 (medium2 420ms · overshoot)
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
    place(N['lift'], 0, 0, 0, 1, 1, 0, self.y + danceY)
    place(N['body'], C.body.x, C.body.y, R(rot), sx, sy, 0, 0)
    place(N['arm-l'], C.armL.x, C.armL.y, R(armL), 1, 1, 0, 0)
    place(N['arm-r'], C.armR.x, C.armR.y, R(-armR), 1, 1, 0, 0)
    place(N['comb'], C.comb.x, C.comb.y, R(self.comb), 1, 1, 0, 0)
    place(N['wattle'], C.wattle.x, C.wattle.y, R(self.wat), 1, 1, 0, 0)
    place(N['beak'], C.beak.x, C.beak.y, 0, beakS, beakS, 0, 0)
    place(N['brow'], 0, 0, 0, 1, 1, 0, -airLift * 1.6 - (if self.armHold > 0 then 0.8 else 0))
    place(N['eyes'], C.eyeCX, C.eyeY, 0, 1, squint, self.gx, self.gy)
    place(N['feet'], 0, 0, 0, 1, 1, 0, if self.air then -1.2 else 0)
    local bubble = N['bubble']
    if bubble then
        bubble.scaleX = bubbleS
        bubble.scaleY = bubbleS
    end
    local bo = self.bubbleOpP
    if bo then bo.value = bubbleA end
    local bp = self.blushP
    if bp then bp.value = 0.5 + 0.5 * self.blush end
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
        line1 = nil, line2 = nil, blushP = nil,
        lookXP = nil, lookYP = nil, lookOnP = nil, idleP = nil, speedP = nil, cheeredP = nil,
        t = 0, danceT = 0, beat = 0,
        y = 0, vy = 0, air = false, jumpIn = -1, jumpV = 0,
        sq = 0, vsq = 0,
        comb = 0, vComb = 0,
        wat = 0, vWat = 0,
        arm = 0, vArm = 0, armHold = 0,
        lean = 0, gx = 0, gy = 0,
        flap = 0, blush = 0, talk = 0,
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

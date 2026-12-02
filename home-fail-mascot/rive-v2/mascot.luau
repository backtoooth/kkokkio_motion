-- HOME-05-001 기상 인증 완료 홈(실패) 꼬끼 엔진 (웹 프로토타입 createSadMascot / SAD_MASCOT_CONFIG v2를 그대로 옮긴 것)
-- 대기: 시무룩. 고개 기울고 내려앉음, 5.2초 한숨(들숨 → 길게 내쉬며 축), 한숨 3번에 1번 "내일 다시!" 다짐(끄덕 + 날개 불끈),
--       눈물 맺혔다 떨어짐(3.4초), 느린 깜빡임, 시선은 살짝 아래
-- 터치(v2): 탭 → 토닥: 살짝 폴짝, 볼 빨개짐, 눈물 쏙(2.2초 뒤 다시), 대사 바뀜
--          길게 누르기(안아 주기)·연타는 없어요. 시선은 캐릭터를 누른 채 끌 때만 따라가요
-- 앱 연결(v2.1): tapped 트리거 → 앱 (사용자 탭으로 폴짝이 시작될 때 한 번, 끌기는 제외)
--               tap 트리거 ← 앱 (탭과 같은 반응을 한 번, tapped는 보내지 않음)
--               hopScale ← 앱 (폴짝 높이 배율, 기본 1, 동작 줄이기면 0.35)
--               대사는 앱이 line1·line2로 정해요. 바뀌면 말풍선이 0.86 → 1.06 → 1, 투명도 0.6 → 1 (bubbleOpacity)

local TAU = math.pi * 2

local C = {
    -- 피벗 (viewBox 72×110 좌표, 웹과 같음)
    body = { x = 36, y = 99 },
    head = { x = 36, y = 84 },
    comb = { x = 34, y = 24 },
    wattle = { x = 31.9, y = 75.8 },
    beak = { x = 28.6, y = 57 },
    armL = { x = 21.5, y = 80 },
    armR = { x = 53, y = 80 },
    tear = { x = 41.2, y = 57.8 },
    eyeY = 52.6, eyeCX = 30.6,
    -- 한숨 주기 (위상 0~1)
    sighPeriod = 5.2, inhaleA = 0, inhaleB = 0.3, exhaleA = 0.28, exhaleB = 0.9,
    sighLift = 0.035, sighDrop = 0.03, headUp = 1.2, headDown = 2.2, armUp = 6, armDown = 4,
    droopTilt = 3, droopSink = 1,
    swayPeriod = 6.8, swayDeg = 1.4,
    resolveEvery = 3, resolveAt = 0.55, resolveNod = 5, resolveArm = 26,
    tearPeriod = 3.4, tearGrowA = 0, tearGrowB = 0.3, tearFallA = 0.55, tearFallB = 0.85, tearDrop = 14, tearWipe = 2.2,
    leanDeg = 2, leanRange = 250, leanSmooth = 5,
    headK = 120, headD = 11,
    combK = 160, combD = 7, combFollow = 0.9, combTakeoff = 140, combLand = -180,
    watK = 55, watD = 2.6, watTakeoff = -160, watLand = 220,
    armK = 220, armD = 12, armHang = -4, armUp2 = 70, armLand = -220, armTuck = -10,
    sqK = 400, sqD = 15, sqLand = -2.2,
    hopV = 170, gravity = 1500, anticipation = 0.1, antKick = -1.6, stretch = 0.06,
    blinkMin = 2.6, blinkMax = 5.5, blinkDur = 0.18,
    gazeMax = 1.2, gazeRange = 140, gazeSmooth = 10, gazeDown = 0.6,
    dragThreshold = 8,   -- 누른 채 이만큼 움직이면 탭이 아니라 끌기
    popDur = 0.30,       -- 말풍선 튀어나옴: 토큰 medium1
    blushDecay = 1, talkDur = 0.6,
}

-- 두 줄 모두 보통 굵기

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
    tearP: Property<number>?,
    t: number, cycleT: number, cycle: number,
    y: number, vy: number, air: boolean, jumpIn: number, jumpV: number,
    sq: number, vsq: number,
    head: number, vHead: number,
    comb: number, vComb: number,
    wat: number, vWat: number,
    arm: number, vArm: number,
    lean: number, gx: number, gy: number,
    blinkIn: number, blinkT: number,
    tearT: number, blush: number, talk: number,
    hasPointer: boolean, px: number, py: number,
    pressing: boolean, pressX: number, pressY: number, dragged: boolean,
    popT: number,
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

-- 구간 [a, b] 안에서 0 → 1 → 0
local function bump(x: number, a: number, b: number): number
    if x > a and x < b then return math.sin(math.pi * (x - a) / (b - a)) end
    return 0
end

-- 구간 [a, b]에서 0 → 1
local function ramp(x: number, a: number, b: number): number
    return clamp((x - a) / (b - a), 0, 1)
end

-- cubic-bezier 이징 (모션 토큰 overshoot = .3, 1.45, .5, 1)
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

local function hop(self: Brain, v: number)
    if self.air or self.jumpIn >= 0 then
        self.vComb += 60
        self.vWat += 80
        return
    end
    local k = hopScale(self)
    self.hopK = k
    self.vsq += C.antKick * k
    self.jumpIn = C.anticipation
    self.jumpV = v * math.sqrt(k)
end

-- 토닥: 살짝 폴짝, 눈물 쏙, 볼 빨개짐
-- 탭 반응: 폴짝 + 볼 빨개짐 + 눈물 닦기 + 고개 들기. 이미 뛰는 중이면 볏·육수만 출렁이고 false
local function react(self: Brain): boolean
    if self.air or self.jumpIn >= 0 then
        hop(self, C.hopV)
        return false
    end
    hop(self, C.hopV)
    self.blush = 1
    self.tearT = -C.tearWipe
    self.vHead -= 40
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
    return x >= mn.x - 8 and x <= mx.x + 8 and y >= mn.y - 8 and y <= mx.y + 8
end

local NAMES = { 'lift', 'body', 'head', 'comb', 'wattle', 'beak', 'arm-l', 'arm-r', 'feet', 'eyes', 'tear',
    'bubble', 'mascotSlot' }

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
    self.tearP = vm:getNumber('tear')
    return true
end

function advance(self: Brain, seconds: number): boolean
    local sp = if self.speedP then self.speedP.value else 1
    local dt = math.min(seconds, 1 / 30) * sp
    self.t += dt
    local t = self.t
    local A = if self.idleP then self.idleP.value else 1
    local sad = 1   -- v2에는 기운 차리기(안아 주기)가 없어 늘 시무룩

    -- 한숨 주기
    local loopOn = A > 0
    if loopOn then self.cycleT += dt end
    local ph = (self.cycleT % C.sighPeriod) / C.sighPeriod
    local cyc = math.floor(self.cycleT / C.sighPeriod)
    local L = (if loopOn then A else 0) * (0.4 + 0.6 * sad)
    local inhale = bump(ph, C.inhaleA, C.inhaleB) * L
    local exhale = bump(ph, C.exhaleA, C.exhaleB) * L
    -- 다짐: 한숨 끝 무렵 고개 끄덕 + 팔 불끈 (3번에 1번)
    local resolving = loopOn and cyc % C.resolveEvery == C.resolveEvery - 1
    local resolve = if resolving then bump(ph, C.resolveAt, C.resolveAt + 0.25) else 0
    if resolving and cyc ~= self.cycle and ph > C.resolveAt then
        self.cycle = cyc
        self.vComb += 90
        self.vWat += 100
    end

    -- 시선: 캐릭터를 누른 채 끌 때만, 또는 앱이 넘겨준 좌표 (앱도 누르고 있을 때만 lookActive를 켜요)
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
    local rot = math.sin(t * TAU / C.swayPeriod) * C.swayDeg * A + self.lean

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

    -- 몸: 들숨에 부풀고 날숨에 축
    self.sq, self.vsq = spring(self.sq, self.vsq, 0, C.sqK, C.sqD, dt)
    local stretch = if self.air then clamp(-self.vy / C.hopV, -1, 1) * C.stretch else 0
    local sy = 1 + inhale * C.sighLift - exhale * C.sighDrop + self.sq + stretch
    local sx = 1 - inhale * C.sighLift * 0.5 + exhale * C.sighDrop * 0.6 - self.sq * 0.6 - stretch * 0.5

    -- 고개: 옆으로 기울고 내려앉음, 한숨에 숙임, 다짐에 끄덕
    local tilt = C.droopTilt * sad + exhale * C.headDown - inhale * C.headUp + resolve * C.resolveNod
    self.head, self.vHead = spring(self.head, self.vHead, tilt, C.headK, C.headD, dt)
    local headY = C.droopSink * sad + exhale * 0.8 - inhale * 0.8

    -- 볏·육수
    self.comb, self.vComb = spring(self.comb, self.vComb, -(rot + self.head) * C.combFollow, C.combK, C.combD, dt)
    self.wat, self.vWat = spring(self.wat, self.vWat, -(rot + self.head), C.watK, C.watD, dt)

    -- 팔: 축 늘어짐 → 한숨 따라 들썩 · 다짐에 불끈 · 점프하면 살짝 들기
    local armTarget = C.armHang * sad + inhale * C.armUp - exhale * C.armDown + resolve * C.resolveArm
    if self.jumpIn >= 0 then armTarget = C.armTuck end
    if self.air then armTarget = C.armUp2 * 0.4 end
    self.arm, self.vArm = spring(self.arm, self.vArm, armTarget, C.armK, C.armD, dt)

    -- 눈물: 맺히고 → 볼을 타고 떨어지고 → 다시 맺힘
    self.tearT += dt
    local tearS, tearY, tearO = 0, 0, 0
    if self.tearT >= 0 then
        local tp = (self.tearT % C.tearPeriod) / C.tearPeriod
        tearS = math.min(1, ramp(tp, C.tearGrowA, C.tearGrowB) * 1.15)
        local fp = ramp(tp, C.tearFallA, C.tearFallB)
        tearY = fp * fp * C.tearDrop
        tearO = (1 - fp) * clamp((sad - 0.5) * 2, 0, 1)
    end

    -- 깜빡임 (느리게)
    local lid = 1
    if self.blinkT >= 0 then
        self.blinkT += dt
        local p = self.blinkT / C.blinkDur
        if p >= 1 then
            self.blinkT = -1
            self.blinkIn = rand(C.blinkMin, C.blinkMax)
        else
            lid = 1 - 0.9 * math.sin(math.pi * p)
        end
    else
        self.blinkIn -= dt
        if self.blinkIn <= 0 then self.blinkT = 0 end
    end

    -- 시선: 기운 없으면 살짝 아래, 누른 채 끌면 그쪽으로
    local gtx, gty = 0, C.gazeDown * sad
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
    self.blush = math.max(0, self.blush - dt * C.blushDecay)
    self.talk = math.max(0, self.talk - dt)
    local beakS = 1 + (if self.talk > 0 then 0.08 * math.abs(math.sin(self.talk * 22)) else 0)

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

    -- 말풍선: 대사가 바뀌면 0.86 → 1.06 @60% → 1 (medium1 300ms · overshoot)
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
    end

    -- 적용
    local R = math.rad
    local N = self.nodes
    place(N['lift'], 0, 0, 0, 1, 1, 0, self.y)
    place(N['body'], C.body.x, C.body.y, R(rot), sx, sy, 0, 0)
    place(N['head'], C.head.x, C.head.y, R(self.head), 1, 1, 0, headY)
    place(N['arm-l'], C.armL.x, C.armL.y, R(self.arm), 1, 1, 0, 0)
    place(N['arm-r'], C.armR.x, C.armR.y, R(-self.arm), 1, 1, 0, 0)
    place(N['comb'], C.comb.x, C.comb.y, R(self.comb), 1, 1, 0, 0)
    place(N['wattle'], C.wattle.x, C.wattle.y, R(self.wat), 1, 1, 0, 0)
    place(N['beak'], C.beak.x, C.beak.y, 0, beakS, beakS, 0, 0)
    place(N['eyes'], C.eyeCX, C.eyeY, 0, 1, lid, self.gx, self.gy)
    local tk = tearY / C.tearDrop
    place(N['tear'], C.tear.x, C.tear.y, 0, tearS * (1 - tk * 0.2), tearS * (1 + tk * 0.25), tearY * 0.12, tearY)
    local tpv = self.tearP
    if tpv then tpv.value = tearO end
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
        self.pressX, self.pressY = p.x, p.y
        self.dragged = false
        self.hasPointer = true
        self.px, self.py = p.x, p.y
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
        lookXP = nil, lookYP = nil, lookOnP = nil, idleP = nil, speedP = nil, tearP = nil,
        t = 0, cycleT = 0, cycle = -1,
        y = 0, vy = 0, air = false, jumpIn = -1, jumpV = 0,
        sq = 0, vsq = 0,
        head = 0, vHead = 0,
        comb = 0, vComb = 0,
        wat = 0, vWat = 0,
        arm = 0, vArm = 0,
        lean = 0, gx = 0, gy = 0,
        blinkIn = rand(C.blinkMin, C.blinkMax), blinkT = -1,
        tearT = 0, blush = 0, talk = 0,
        hasPointer = false, px = 0, py = 0,
        pressing = false, pressX = 0, pressY = 0, dragged = false,
        popT = -1,
        init = init,
        advance = advance,
        pointerDown = pointerDown,
        pointerUp = pointerUp,
        pointerMove = pointerMove,
        pointerExit = pointerExit,
    }
end

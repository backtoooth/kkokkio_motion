-- HOME-05-001 기상 인증 완료 홈(실패) 꼬끼 엔진 (웹 프로토타입 createSadMascot / SAD_MASCOT_CONFIG v2를 그대로 옮긴 것)
-- 대기: 시무룩. 고개 기울고 내려앉음, 5.2초 한숨(들숨 → 길게 내쉬며 축), 한숨 3번에 1번 "내일 다시!" 다짐(끄덕 + 날개 불끈),
--       눈물 맺혔다 떨어짐(3.4초), 느린 깜빡임, 시선은 살짝 아래
-- 터치(v2): 탭 → 토닥: 살짝 폴짝, 볼 빨개짐, 눈물 쏙(2.2초 뒤 다시), 대사 바뀜
--          길게 누르기(안아 주기)·연타는 없어요. 시선은 캐릭터를 누른 채 끌 때만 따라가요
-- 앱 연결(v3): tapped 트리거 → 앱 (사용자 탭으로 폴짝이 시작될 때 한 번, 끌기는 제외)
--               tap 트리거 ← 앱 (탭과 같은 반응을 한 번, tapped는 보내지 않음)
--               hopScale ← 앱 (폴짝 높이 배율, 기본 1, 동작 줄이기면 0.35)
-- v4 (kk_kkokki_v04): 한 파일 안의 상태 4번(sad) 꼬끼예요. 감독 스크립트가 정한 shown이 4일 때만 움직이고 터치·트리거를 받아요
--               말풍선은 앱이 그려요(이 스크립트는 대사를 모르고, 앱이 talk 트리거를 쏘면 부리만 0.6초 뻐끔거려요)

local TAU = math.pi * 2

local C = {
    -- 피벗 (꼬끼 칸 72×110 좌표, 새 그림 character_ver.01 기준)
    body = { x = 36, y = 99 },
    head = { x = 36, y = 84 },
    comb = { x = 35, y = 25 },
    wattle = { x = 31.9, y = 76.5 },
    beak = { x = 28.7, y = 57 },
    armL = { x = 24, y = 79.5 },
    armR = { x = 48, y = 79.5 },
    tear = { x = 42, y = 58 },
    eyeY = 52.7, eyeCX = 30.7,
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
    blushDecay = 1, talkDur = 0.6,
}

-- 두 줄 모두 보통 굵기

type Brain = {
    tappedP: PropertyTrigger?, hopScaleP: Property<number>?, shownP: Property<number>?, poseXP: Property<number>?, poseYP: Property<number>?, hopK: number,
    nodes: { [string]: NodeData },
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
}

local function rand(a: number, b: number): number
    return a + math.random() * (b - a)
end

local function clamp(v: number, a: number, b: number): number
    if v < a then return a end
    if v > b then return b end
    return v
end

-- 한 파일 안의 상태 번호: 0 home · 1 wake · 2 success · 3 sleep · 4 sad. 이 꼬끼는 4번
local MY_STATE = 4

-- 지금 보이는 상태(shown)가 이 꼬끼일 때만 true. shown이 없으면(이 아트보드만 따로 열면) 늘 true
local function active(self: Brain): boolean
    local p = self.shownP
    if p == nil then return true end
    return math.floor(p.value + 0.5) == MY_STATE
end

-- 꼬끼 그림(mascot, 꼬끼 칸 72×110 안). 보일 때는 감독이 정한 poseSX·poseSY로 발밑 가운데(36, 110)를 기준 삼아 웅크렸다 펴지고,
-- 안 보일 때는 x를 10000 밀어 둬요 (감독은 값만 쓰고, 꼬끼 자리는 꼬끼가 스스로 정해요)
local function placeRoot(self: Brain, on: boolean)
    local r = self.nodes['mascot']
    if r == nil then return end
    local sx = if on and self.poseXP then (self.poseXP :: Property<number>).value else 1
    local sy = if on and self.poseYP then (self.poseYP :: Property<number>).value else 1
    local x = 36 * (1 - sx) + (if on then 0 else 10000)
    local y = 110 * (1 - sy)
    if r.x ~= x then r.x = x end
    if r.y ~= y then r.y = y end
    if r.scaleX ~= sx then r.scaleX = sx end
    if r.scaleY ~= sy then r.scaleY = sy end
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
    'mascotSlot', 'mascot' }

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
    self.blushP = vm:getNumber('blush')
    self.lookXP = vm:getNumber('lookX')
    self.lookYP = vm:getNumber('lookY')
    self.lookOnP = vm:getBoolean('lookActive')
    self.idleP = vm:getNumber('idle')
    self.speedP = vm:getNumber('speed')
    self.tappedP = vm:getTrigger('tapped')
    self.hopScaleP = vm:getNumber('hopScale')
    self.shownP = vm:getNumber('shown')
    self.poseXP = vm:getNumber('poseSX')
    self.poseYP = vm:getNumber('poseSY')
    local tp = vm:getTrigger('tap')
    if tp then
        tp:addListener(function()
            if active(self) then react(self) end
        end)
    end
    -- 앱이 말풍선 대사를 바꿀 때 talk를 쏘면 부리가 0.6초 뻐끔거려요
    local tk = vm:getTrigger('talk')
    if tk then
        tk:addListener(function()
            if active(self) then self.talk = C.talkDur end
        end)
    end
    self.tearP = vm:getNumber('tear')
    return true
end

function advance(self: Brain, seconds: number): boolean
    -- 다른 상태가 보이는 중이면 멀리 치워 두고 멈춰 있어요 (blush 같은 공용 값도 쓰지 않아요)
    local on = active(self)
    placeRoot(self, on)
    if not on then return true end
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
    local bp = self.blushP
    if bp then bp.value = 0.5 + 0.5 * self.blush end
    return true
end

function pointerDown(self: Brain, event: PointerEvent)
    local p = event.position
    if active(self) and insideMascot(self, p.x, p.y) then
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
        tappedP = nil, hopScaleP = nil, shownP = nil, poseXP = nil, poseYP = nil, hopK = 1,
        blushP = nil,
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
        init = init,
        advance = advance,
        pointerDown = pointerDown,
        pointerUp = pointerUp,
        pointerMove = pointerMove,
        pointerExit = pointerExit,
    }
end

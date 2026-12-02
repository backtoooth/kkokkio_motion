-- HOME-01-001 꼬끼 엔진 (웹 프로토타입 createMascot / MASCOT_CONFIG를 그대로 옮긴 것)
-- v2: 대기 반응 + 탭(대사 바뀜)만. 길게 누르기·연타는 없어요
-- 시선: 캐릭터를 누른 채 끌 때만 손가락을 따라가요 (앱이 lookActive로 넘겨줄 때도)
-- 대기: 숨쉬기, 흔들림, 볏·육수 스프링, 무작위 깜빡임, 두리번
-- 앱 연결(v2.1): tapped 트리거 → 앱 (사용자 탭으로 폴짝이 시작될 때 한 번, 끌기는 제외)
--               tap 트리거 ← 앱 (탭과 같은 반응을 한 번, tapped는 보내지 않음)
--               hopScale ← 앱 (폴짝 높이 배율, 기본 1, 동작 줄이기면 0.35)
--               대사는 앱이 line1·line2로 정해요. 바뀌면 말풍선이 0.86 → 1.06 → 1, 투명도 0.6 → 1 (bubbleOpacity)

local TAU = math.pi * 2

local C = {
    -- 피벗 (viewBox 72×110 좌표, 웹과 같음)
    body = { x = 36, y = 99 },
    comb = { x = 34, y = 24.5 },
    wattle = { x = 28.8, y = 68.3 },
    beak = { x = 29.2, y = 61.6 },
    armL = { x = 18.6, y = 83 },
    armR = { x = 51.8, y = 84 },
    eyeY = 52.2,
    eyeCX = 28.7,
    breathePeriod = 2.6, breatheY = 0.022, breatheX = 0.014,
    swayPeriod = 5.4, swayDeg = 1.6,
    leanDeg = 2.5, leanRange = 250, leanSmooth = 6,
    combK = 160, combD = 7, combIdle = 2.5, combLag = 0.35, combFollow = 0.9, combTakeoff = 140, combLand = -180,
    watK = 55, watD = 2.6, watIdle = 2, watPeriod = 3.1, watTakeoff = -160, watLand = 220,
    armUp = 78, armFall = 0.3, armTuck = -8, armK = 260, armD = 13, armIdle = 1.5, armLand = -260,
    sqK = 420, sqD = 16, sqLand = -2.4,
    hopV = 230, gravity = 1500, anticipation = 0.09, antKick = -1.8, stretch = 0.07,
    blinkMin = 2.2, blinkMax = 5.0, blinkDur = 0.14, blinkDouble = 0.25,
    gazeMax = 1.6, gazeRange = 140, gazeSmooth = 16, gazeIdleAfter = 2.5, glanceMin = 1.6, glanceMax = 4,
    dragThreshold = 8,   -- 누른 채 이만큼 움직이면 탭이 아니라 끌기
    popDur = 0.30,       -- 말풍선 튀어나옴: 토큰 medium1
    happyDur = 0.7, blushDecay = 1.2, talkDur = 0.6,
}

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
    t: number,
    y: number, vy: number, air: boolean, jumpIn: number, jumpV: number,
    sq: number, vsq: number,
    comb: number, vComb: number,
    wat: number, vWat: number,
    arm: number, vArm: number,
    lean: number, gx: number, gy: number,
    glanceIn: number, glanceX: number, glanceY: number,
    blinkIn: number, blinkT: number,
    happy: number, blush: number, talk: number,
    hasPointer: boolean, px: number, py: number, pointerAt: number,
    pressing: boolean, pressAt: number, pressX: number, pressY: number, dragged: boolean,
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

-- 탭 반응: 폴짝 + 웃는 눈 + 볼 빨개짐. 이미 뛰는 중이면 볏·육수만 출렁이고 false
local function react(self: Brain): boolean
    if self.air or self.jumpIn >= 0 then
        hop(self, C.hopV)
        return false
    end
    hop(self, C.hopV)
    self.happy = C.happyDur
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

local NAMES = { 'lift', 'body', 'feet', 'comb', 'wattle', 'beak', 'eyes', 'eyes-happy', 'arm-l', 'arm-r', 'blush', 'bubble', 'mascotSlot' }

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
    return true
end

function advance(self: Brain, seconds: number): boolean
    local sp = if self.speedP then self.speedP.value else 1
    local dt = math.min(seconds, 1 / 30) * sp
    self.t += dt
    local t = self.t
    local A = if self.idleP then self.idleP.value else 1

    -- 숨쉬기 · 흔들림
    local breath = math.sin(t * TAU / C.breathePeriod) * A
    local sway = math.sin(t * TAU / C.swayPeriod) * C.swayDeg * A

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

    -- 기울기
    local leanTarget = if live then clamp(dx / C.leanRange, -1, 1) * C.leanDeg else 0
    self.lean += (leanTarget - self.lean) * math.min(1, dt * C.leanSmooth)
    local rot = sway + self.lean

    -- 점프 물리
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

    -- 스쿼시 (+ 공중에서 늘어남)
    self.sq, self.vsq = spring(self.sq, self.vsq, 0, C.sqK, C.sqD, dt)
    local stretch = if self.air then clamp(-self.vy / C.hopV, -1, 1) * C.stretch else 0
    local sy = 1 + breath * C.breatheY + self.sq + stretch
    local sx = 1 - breath * C.breatheX - self.sq * 0.6 - stretch * 0.5

    -- 볏: 숨쉬기보다 한 박자 늦게 + 몸 회전 반대로 / 육수: 진자
    local combTarget = math.sin((t - C.combLag) * TAU / C.breathePeriod) * C.combIdle * A - rot * C.combFollow
    self.comb, self.vComb = spring(self.comb, self.vComb, combTarget, C.combK, C.combD, dt)
    local watTarget = -rot + math.sin(t * TAU / C.watPeriod) * C.watIdle * A
    self.wat, self.vWat = spring(self.wat, self.vWat, watTarget, C.watK, C.watD, dt)

    -- 팔: 준비할 땐 붙이고, 올라갈 땐 번쩍, 내려오며 천천히
    local armTarget = breath * C.armIdle
    if self.jumpIn >= 0 then armTarget = C.armTuck end
    if self.air then
        local boost = clamp(self.jumpV / C.hopV, 1, 1.2)
        local falling = if self.vy > 0 then clamp(self.vy / self.jumpV, 0, 1) else 0
        armTarget = C.armUp * boost * (1 - falling * (1 - C.armFall))
    end
    self.arm, self.vArm = spring(self.arm, self.vArm, armTarget, C.armK, C.armD, dt)

    -- 깜빡임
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
        if self.blinkIn <= 0 then self.blinkT = 0 end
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

    -- 표정 상태
    self.happy = math.max(0, self.happy - dt)
    self.blush = math.max(0, self.blush - dt * C.blushDecay)
    self.talk = math.max(0, self.talk - dt)
    local happy = self.happy > 0
    local beakS = 1
    if self.talk > 0 then beakS = 1 + 0.1 * math.abs(math.sin(self.talk * 22)) end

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

    -- 말풍선: 대사가 바뀌면 0.86 → 1.06 @60% → 1 로 튀어나와요 (medium1 300ms · overshoot)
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
    place(N['comb'], C.comb.x, C.comb.y, R(self.comb), 1, 1, 0, 0)
    place(N['wattle'], C.wattle.x, C.wattle.y, R(self.wat), 1, 1, 0, 0)
    place(N['beak'], C.beak.x, C.beak.y, 0, beakS, beakS, 0, 0)
    place(N['arm-l'], C.armL.x, C.armL.y, R(self.arm), 1, 1, 0, 0)
    place(N['arm-r'], C.armR.x, C.armR.y, R(-self.arm), 1, 1, 0, 0)
    place(N['eyes'], C.eyeCX, C.eyeY, 0, if happy then 0 else 1, lid, self.gx, self.gy)
    place(N['eyes-happy'], C.eyeCX, C.eyeY, 0, if happy then 1 else 0, 1, self.gx * 0.5, self.gy * 0.5)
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
        lookXP = nil, lookYP = nil, lookOnP = nil, idleP = nil, speedP = nil,
        t = 0,
        y = 0, vy = 0, air = false, jumpIn = -1, jumpV = 0,
        sq = 0, vsq = 0,
        comb = 0, vComb = 0,
        wat = 0, vWat = 0,
        arm = 0, vArm = 0,
        lean = 0, gx = 0, gy = 0,
        glanceIn = 2, glanceX = 0, glanceY = 0,
        blinkIn = rand(C.blinkMin, C.blinkMax), blinkT = -1,
        happy = 0, blush = 0, talk = 0,
        hasPointer = false, px = 0, py = 0, pointerAt = -99,
        pressing = false, pressAt = 0, pressX = 0, pressY = 0, dragged = false,
        popT = -1,
        init = init,
        advance = advance,
        pointerDown = pointerDown,
        pointerUp = pointerUp,
        pointerMove = pointerMove,
        pointerExit = pointerExit,
    }
end

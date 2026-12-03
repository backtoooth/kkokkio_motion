-- HOME-01-001 기상 대기 홈(알람 꺼짐) 꼬끼 엔진 (웹 프로토타입 createSleepMascot / SLEEP_MASCOT_CONFIG v2를 그대로 옮긴 것)
-- 대기: 앉아서 졸기. 4.2초 느린 숨, 가끔 꾸벅(1.6초 고개가 떨어졌다 화들짝), 머리 위 Zzz 3개
-- 터치(v2): 탭 → 움찔 폴짝 + 눈 반쯤 뜸 + 대사 바뀜. 두 번째 대사는 잠꼬대라 눈을 뜨지 않아요
--          길게 누르기·연타는 없어요. 시선은 캐릭터를 누른 채 끌 때만(자는 중엔 몸만 살짝, 깨어 있으면 눈도)
-- 앱: showBubble = false 이면 말풍선을 숨겨요 (알림 권한 꺼짐 화면)
-- 앱 연결(v3): tapped 트리거 → 앱 (사용자 탭으로 폴짝이 시작될 때 한 번, 끌기는 제외)
--               tap 트리거 ← 앱 (탭과 같은 반응을 한 번, tapped는 보내지 않음)
--               hopScale ← 앱 (폴짝 높이 배율, 기본 1, 동작 줄이기면 0.35)
-- v4 (kk_kkokki_v04): 한 파일 안의 상태 3번(sleep) 꼬끼예요. 감독 스크립트가 정한 shown이 3일 때만 움직이고 터치·트리거를 받아요
--               말풍선은 앱이 그려요(이 스크립트는 대사를 모르고, 앱이 talk 트리거를 쏘면 부리만 0.6초 뻐끔거려요)

local TAU = math.pi * 2

local C = {
    -- 피벗 (Figma 캐릭터 72×104 좌표 = 웹 viewBox 0 -6 72 110과 같음. Rive에서는 ViewBox 노드가 y=6에 있어요)
    body = { x = 33.5, y = 98 },
    head = { x = 32, y = 82 },
    comb = { x = 38, y = 23 },
    wattle = { x = 30, y = 63 },
    beak = { x = 28, y = 59.5 },
    armL = { x = 19.6, y = 77 },
    armR = { x = 49.2, y = 78.6 },
    footL = { x = 20, y = 93 },
    footR = { x = 39, y = 94 },
    eyeY = 50.5, eyeCX = 30, viewY = 6,
    -- 잠
    sleepPeriod = 4.2, sleepScaleY = 0.03, sleepScaleX = 0.016, headNod = 2.6, headDrop = 0.6, beakPuff = 0.06, armSway = 2,
    dozeMin = 7, dozeMax = 11, dozeDroop = 7, dozeSink = 1.6, dozeKick = -260,
    swayPeriod = 6.5, swayDeg = 1.2,
    leanDeg = 1.5, leanRange = 250, leanSmooth = 3,
    zCount = 3, zPeriod = 3.6, zRise = 22, zDrift = 8, zFromX = 64, zFromY = 30, zSize0 = 7, zSize1 = 12,
    headK = 90, headD = 9,
    combK = 160, combD = 7, combFollow = 0.9, combStartle = 160, combLand = -140,
    watK = 55, watD = 2.6, watStartle = -150, watLand = 180,
    armK = 200, armD = 12, armStartle = 24,
    footK = 220, footD = 10, footKick = 260,
    sqK = 380, sqD = 15, sqLand = -2,
    hopV = 150, gravity = 1500, anticipation = 0.07, antKick = -1.2,
    wakeOpen = 0.6, tapAwake = 1.7, openSpeed = 9, closeSpeed = 2.2,
    gazeMax = 1.2, gazeRange = 140, gazeSmooth = 10,
    dragThreshold = 8,   -- 누른 채 이만큼 움직이면 탭이 아니라 끌기
    blushDecay = 0.8, talkDur = 0.6,
}

-- Figma 말풍선은 두 줄 모두 보통 굵기

type Brain = {
    tappedP: PropertyTrigger?, hopScaleP: Property<number>?, shownP: Property<number>?, poseXP: Property<number>?, poseYP: Property<number>?, hopK: number,
    nodes: { [string]: NodeData },
    blushP: Property<number>?,
    lookXP: Property<number>?,
    lookYP: Property<number>?,
    lookOnP: Property<boolean>?,
    idleP: Property<number>?,
    speedP: Property<number>?,
    zP: { Property<number> },
    t: number,
    y: number, vy: number, air: boolean, jumpIn: number, jumpV: number,
    sq: number, vsq: number,
    head: number, vHead: number,
    comb: number, vComb: number,
    wat: number, vWat: number,
    arm: number, vArm: number,
    foot: number, vFoot: number,
    lean: number, gx: number, gy: number,
    dozeIn: number, dozeT: number,
    awake: number, open: number, openTarget: number, zFade: number,
    blush: number, talk: number,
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

-- 한 파일 안의 상태 번호: 0 home · 1 wake · 2 success · 3 sleep · 4 sad. 이 꼬끼는 3번
local MY_STATE = 3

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

local function ease(x: number): number
    return x * x * (3 - 2 * x)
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
    if self.air or self.jumpIn >= 0 then return end
    local k = hopScale(self)
    self.hopK = k
    self.vsq += C.antKick * k
    self.jumpIn = C.anticipation
    self.jumpV = v * math.sqrt(k)
end

-- 깜짝: 고개가 번쩍 들리고 팔·발이 움찔, 눈을 반쯤 떠요
local function startle(self: Brain, open: number, awake: number)
    self.dozeT = -1
    self.dozeIn = rand(C.dozeMin, C.dozeMax)
    self.vHead -= 120
    self.vComb += C.combStartle
    self.vWat += C.watStartle
    self.vArm += C.armStartle * 10
    self.vFoot += C.footKick
    self.openTarget = open
    self.awake = awake
end

-- 탭 반응: 화들짝 + 폴짝 + 눈 반쯤 뜸 + 볼 빨개짐. 이미 뛰는 중이면 볏만 출렁이고 false
-- (v3: 대사를 앱이 정하므로 잠꼬대 대사 때 눈을 뜨지 않던 분기는 뺐어요)
local function react(self: Brain): boolean
    if self.air or self.jumpIn >= 0 then
        self.vComb += 80
        return false
    end
    startle(self, C.wakeOpen, C.tapAwake)
    hop(self, C.hopV)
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
    return x >= mn.x - 8 and x <= mx.x + 8 and y >= mn.y - 8 and y <= mx.y + 8
end

local NAMES = { 'lift', 'body', 'head', 'comb', 'wattle', 'beak', 'arm-l', 'arm-r', 'foot-l', 'foot-r',
    'eyes-open', 'eyes-closed', 'z1', 'z2', 'z3', 'mascotSlot', 'mascot' }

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
    for i = 1, C.zCount do
        local p = vm:getNumber('z' .. i)
        if p then table.insert(self.zP, p) end
    end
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

    -- 잠: 느린 숨 (들숨에 고개 들고, 날숨에 꾸벅)
    local asleep = self.awake <= 0
    local br = math.sin(t * TAU / C.sleepPeriod) * A
    local sway = math.sin(t * TAU / C.swayPeriod) * C.swayDeg * A

    -- 꾸벅: 천천히 떨어졌다가(1.6초) 화들짝 원위치
    local droop = 0
    if asleep and A > 0 then
        if self.dozeT < 0 then
            self.dozeIn -= dt
            if self.dozeIn <= 0 then self.dozeT = 0 end
        end
        if self.dozeT >= 0 then
            self.dozeT += dt
            droop = ease(clamp(self.dozeT / C.dozeSink, 0, 1)) * C.dozeDroop
            if self.dozeT >= C.dozeSink then
                self.dozeT = -1
                self.dozeIn = rand(C.dozeMin, C.dozeMax)
                self.vHead += C.dozeKick
                self.vComb += C.combStartle
                self.vWat += 120
                self.vFoot += C.footKick * 0.5
            end
        end
    end

    -- 깨어 있는 시간 · 눈 뜨기
    if self.awake > 0 then
        self.awake -= dt
        if self.awake <= 0 then
            self.openTarget = 0
            self.dozeIn = 0.6
        end
    end
    local os = if self.openTarget > self.open then C.openSpeed else C.closeSpeed
    self.open += (self.openTarget - self.open) * math.min(1, dt * os)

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
        dy = pty - (oy + C.viewY + C.eyeY)
    end
    -- 자는 중엔 몸만 살짝 기울고, 깨어 있으면 눈도 따라가요
    local leanTarget = if live then clamp(dx / C.leanRange, -1, 1) * C.leanDeg else 0
    self.lean += (leanTarget - self.lean) * math.min(1, dt * C.leanSmooth)
    local rot = sway + self.lean

    -- 점프 (앉은 채 폴짝)
    if self.jumpIn >= 0 then
        self.jumpIn -= dt
        if self.jumpIn < 0 then
            self.vy = -self.jumpV
            self.air = true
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
            self.vFoot += C.footKick * 0.4
        end
    end

    -- 몸: 숨
    self.sq, self.vsq = spring(self.sq, self.vsq, 0, C.sqK, C.sqD, dt)
    local breathY = if asleep then br * C.sleepScaleY else br * C.sleepScaleY * 0.4
    local sy = 1 + breathY + self.sq
    local sx = 1 - (if asleep then br * C.sleepScaleX else 0) - self.sq * 0.5

    -- 고개: 날숨에 숙이고, 꾸벅, 깨어 있으면 들어요 (head는 숙인 각도)
    local nod = if asleep then (-br * 0.5 + 0.5) * C.headNod + droop else -2 * self.open
    self.head, self.vHead = spring(self.head, self.vHead, nod, C.headK, C.headD, dt)
    local headRot = -self.head   -- 얼굴이 왼쪽을 보고 있어서, 숙이면 반시계(−)
    local headY = if asleep then (-br * 0.5 + 0.5) * C.headDrop + droop * 0.12 else 0

    -- 볏·육수
    self.comb, self.vComb = spring(self.comb, self.vComb, -(rot + headRot) * C.combFollow, C.combK, C.combD, dt)
    self.wat, self.vWat = spring(self.wat, self.vWat, -(rot + headRot), C.watK, C.watD, dt)

    -- 팔·발
    local armTarget = if asleep then br * C.armSway else 6 * self.open
    self.arm, self.vArm = spring(self.arm, self.vArm, armTarget, C.armK, C.armD, dt)
    self.foot, self.vFoot = spring(self.foot, self.vFoot, 0, C.footK, C.footD, dt)

    -- 부리: 자면서 숨 따라 살짝, 깨어서 말하면 오물오물
    self.talk = math.max(0, self.talk - dt)
    local beakSy = 1 + (if asleep then (br * 0.5 + 0.5) * C.beakPuff else 0)
    if self.talk > 0 and self.open > 0.3 then beakSy += 0.1 * math.abs(math.sin(self.talk * 22)) end

    -- 시선 (깨어 있을 때만)
    local gtx, gty = 0, 0
    if live and self.open > 0.3 then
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

    -- Zzz: 자는 동안만 차례로 떠올라요
    local zOn = if asleep and A > 0 then 1 else 0
    self.zFade += (zOn - self.zFade) * math.min(1, dt * (if asleep then 1.5 else 8))


    -- 적용
    local R = math.rad
    local N = self.nodes
    place(N['lift'], 0, 0, 0, 1, 1, 0, self.y)
    place(N['body'], C.body.x, C.body.y, R(rot), sx, sy, 0, 0)
    place(N['head'], C.head.x, C.head.y, R(headRot), 1, 1, 0, headY)
    place(N['comb'], C.comb.x, C.comb.y, R(self.comb), 1, 1, 0, 0)
    place(N['wattle'], C.wattle.x, C.wattle.y, R(self.wat), 1, 1, 0, 0)
    place(N['beak'], C.beak.x, C.beak.y, 0, 1, beakSy, 0, 0)
    place(N['arm-l'], C.armL.x, C.armL.y, R(self.arm), 1, 1, 0, 0)
    place(N['arm-r'], C.armR.x, C.armR.y, R(-self.arm), 1, 1, 0, 0)
    place(N['foot-l'], C.footL.x, C.footL.y, R(-self.foot * 0.08), 1, 1, 0, 0)
    place(N['foot-r'], C.footR.x, C.footR.y, R(self.foot * 0.08), 1, 1, 0, 0)
    local op = clamp(self.open, 0, 1)
    local isOpen = op >= 0.15
    place(N['eyes-closed'], C.eyeCX, C.eyeY, 0, 1, if isOpen then 0 else 1, 0, 0)
    place(N['eyes-open'], C.eyeCX, C.eyeY, 0, 1, if isOpen then math.max(0.15, op) else 0, self.gx, self.gy)
    for i = 1, C.zCount do
        local p = ((t / C.zPeriod) + (i - 1) / C.zCount) % 1
        local x = C.zFromX + p * C.zDrift + math.sin(p * TAU) * 1.5
        local y = C.zFromY - p * C.zRise
        local k = (C.zSize0 + (C.zSize1 - C.zSize0) * p) / 10
        place(N['z' .. i], 0, 0, R(-12 + p * 18), k, k, x, y)
        local zp = self.zP[i]
        if zp then zp.value = math.sin(math.pi * p) * self.zFade end
    end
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
        lookXP = nil, lookYP = nil, lookOnP = nil, idleP = nil, speedP = nil,
        zP = {},
        t = 0,
        y = 0, vy = 0, air = false, jumpIn = -1, jumpV = 0,
        sq = 0, vsq = 0,
        head = 0, vHead = 0,
        comb = 0, vComb = 0,
        wat = 0, vWat = 0,
        arm = 0, vArm = 0,
        foot = 0, vFoot = 0,
        lean = 0, gx = 0, gy = 0,
        dozeIn = rand(C.dozeMin, C.dozeMax), dozeT = -1,
        awake = 0, open = 0, openTarget = 0, zFade = 1,
        blush = 0, talk = 0,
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

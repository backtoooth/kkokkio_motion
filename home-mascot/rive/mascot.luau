-- HOME-01-001 꼬끼 엔진 (웹 프로토타입 createMascot / MASCOT_CONFIG를 그대로 옮긴 것)
-- 터치: 탭 → 점프, 0.45초 이상 누르기 → 웅크림 후 큰 점프, 1.4초 안 4번 → 어지러움
-- 대기: 숨쉬기, 흔들림, 볏·육수 스프링, 무작위 깜빡임, 두리번, 시선 추적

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
    armUp = 78, armFall = 0.3, armTuck = -8, armK = 260, armD = 13, armIdle = 1.5, armLand = -260, armFlail = 28,
    sqK = 420, sqD = 16, sqLand = -2.4,
    hopV = 230, hopBig = 300, gravity = 1500, anticipation = 0.09, antKick = -1.8, stretch = 0.07,
    blinkMin = 2.2, blinkMax = 5.0, blinkDur = 0.14, blinkDouble = 0.25,
    gazeMax = 1.6, gazeRange = 140, gazeSmooth = 16, gazeIdleAfter = 2.5, glanceMin = 1.6, glanceMax = 4,
    pressHold = 0.45, crouch = 0.1,
    dizzyTaps = 4, dizzyWindow = 1.4, dizzyDur = 1.1, dizzyDeg = 8, dizzyHz = 6,
    happyDur = 0.7, blushDecay = 1.2, talkDur = 0.6, revertAfter = 3.2,
}

type Line = { a: string, b: string }
local LINE_IDLE: Line = { a = '알람까지', b = '6분 남았다꼬!' }
local LINES_TAP: { Line } = {
    { a = '히히', b = '간지럽다꼬!' },
    { a = '꼬끼오!', b = '6분 뒤에 깨워준다꼬!' },
    { a = '오늘도', b = '갓생 살자꼬!' },
    { a = '벌써 일어났냐꼬?', b = '대단하다꼬!' },
}
local LINE_LONG: Line = { a = '꼬끼오~!', b = '힘껏 뛰었다꼬!' }
local LINE_DIZZY: Line = { a = '으어어', b = '어지럽다꼬…!' }

type Brain = {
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
    happy: number, blush: number, talk: number, dizzy: number,
    hasPointer: boolean, px: number, py: number, pointerAt: number,
    pressing: boolean, pressAt: number, crouched: boolean,
    taps: { number }, lineIdx: number,
    revertIn: number, popT: number,
}

local function rand(a: number, b: number): number
    return a + math.random() * (b - a)
end

local function clamp(v: number, a: number, b: number): number
    if v < a then return a end
    if v > b then return b end
    return v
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

local function say(self: Brain, line: Line, sticky: boolean)
    local l1, l2 = self.line1, self.line2
    if l1 then l1.value = line.a end
    if l2 then l2.value = line.b end
    self.talk = C.talkDur
    self.popT = 0
    self.revertIn = if sticky then -1 else C.revertAfter
end

local function hop(self: Brain, v: number)
    if self.air or self.jumpIn >= 0 then
        self.vComb += 60
        self.vWat += 80
        return
    end
    self.vsq += C.antKick
    self.jumpIn = C.anticipation
    self.jumpV = v
end

local function dizzy(self: Brain)
    self.dizzy = C.dizzyDur
    self.happy = 0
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
    self.happy = C.happyDur
    self.blush = 1
    self.lineIdx = (self.lineIdx % #LINES_TAP) + 1
    say(self, LINES_TAP[self.lineIdx], false)
end

local function pressEnd(self: Brain)
    if not self.pressing then return end
    self.pressing = false
    if self.crouched then
        self.crouched = false
        self.happy = 0.8
        self.blush = 1
        hop(self, C.hopBig)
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

    -- 숨쉬기 · 흔들림
    local breath = math.sin(t * TAU / C.breathePeriod) * A
    local sway = math.sin(t * TAU / C.swayPeriod) * C.swayDeg * A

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

    -- 기울기 + 어지러움
    local leanTarget = if live then clamp(dx / C.leanRange, -1, 1) * C.leanDeg else 0
    self.lean += (leanTarget - self.lean) * math.min(1, dt * C.leanSmooth)
    local shake = 0
    if self.dizzy > 0 then
        self.dizzy -= dt
        local env = math.sin(math.pi * clamp(self.dizzy / C.dizzyDur, 0, 1))
        shake = math.sin(t * TAU * C.dizzyHz) * C.dizzyDeg * env
    end
    local rot = sway + self.lean + shake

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
            self.vsq += C.sqLand
            self.vComb += C.combLand
            self.vWat += C.watLand
            self.vArm += C.armLand
        end
    end

    -- 스쿼시 (+ 공중에서 늘어남)
    self.sq, self.vsq = spring(self.sq, self.vsq, if self.crouched then -C.crouch else 0, C.sqK, C.sqD, dt)
    local stretch = if self.air then clamp(-self.vy / C.hopV, -1, 1) * C.stretch else 0
    local sy = 1 + breath * C.breatheY + self.sq + stretch
    local sx = 1 - breath * C.breatheX - self.sq * 0.6 - stretch * 0.5

    -- 볏: 숨쉬기보다 한 박자 늦게 + 몸 회전 반대로 / 육수: 진자
    local combTarget = math.sin((t - C.combLag) * TAU / C.breathePeriod) * C.combIdle * A - rot * C.combFollow
    self.comb, self.vComb = spring(self.comb, self.vComb, combTarget, C.combK, C.combD, dt)
    local watTarget = -rot + math.sin(t * TAU / C.watPeriod) * C.watIdle * A
    self.wat, self.vWat = spring(self.wat, self.vWat, watTarget, C.watK, C.watD, dt)

    -- 팔: 준비·웅크림엔 붙이고, 올라갈 땐 번쩍, 내려오며 천천히
    local armTarget = breath * C.armIdle
    if self.jumpIn >= 0 or self.crouched then armTarget = C.armTuck end
    if self.air then
        local boost = clamp(self.jumpV / C.hopV, 1, 1.2)
        local falling = if self.vy > 0 then clamp(self.vy / self.jumpV, 0, 1) else 0
        armTarget = C.armUp * boost * (1 - falling * (1 - C.armFall))
    end
    if self.dizzy > 0 then
        armTarget += math.sin(t * TAU * C.dizzyHz * 1.3) * C.armFlail * math.sin(math.pi * clamp(self.dizzy / C.dizzyDur, 0, 1))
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

    -- 표정 상태
    self.happy = math.max(0, self.happy - dt)
    self.blush = math.max(0, self.blush - dt * C.blushDecay)
    self.talk = math.max(0, self.talk - dt)
    local happy = (self.happy > 0 or self.crouched) and self.dizzy <= 0
    local beakS = 1
    if self.talk > 0 then beakS = 1 + 0.1 * math.abs(math.sin(self.talk * 22)) end

    -- 말풍선: 대사가 바뀌면 0.86 → 1.06 → 1 로 튀어나와요 (280ms), 3.2초 뒤 원래 대사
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
            local e = (p - 0.6) / 0.4
            bubbleS = 1.06 + (1 - 1.06) * e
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
    local bp = self.blushP
    if bp then bp.value = 0.5 + 0.5 * self.blush end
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
        happy = 0, blush = 0, talk = 0, dizzy = 0,
        hasPointer = false, px = 0, py = 0, pointerAt = -99,
        pressing = false, pressAt = 0, crouched = false,
        taps = {}, lineIdx = 0,
        revertIn = -1, popT = -1,
        init = init,
        advance = advance,
        pointerDown = pointerDown,
        pointerUp = pointerUp,
        pointerMove = pointerMove,
        pointerExit = pointerExit,
    }
end

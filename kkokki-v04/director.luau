-- 꼬끼 감독 (kk_kkokki_v04) — 한 파일 안의 꼬끼 5개 중 무엇을 보일지 정하고, 바뀔 때 자세 바꾸기 모션을 해요
-- 앱이 state를 바꾸면 (0 home · 1 wake · 2 success · 3 sleep · 4 sad) E1 mascotSwap (웹 프로토타입 swapPose와 같음):
--   1) 웅크림   (1, 1) → (1.16, 0.74)                      220ms · accelerate (토큰 short2)
--   2) 바꿔 끼움 shown = state + 먼지 퐁 7개                 620ms · decelerate (토큰 long2)
--   3) 펴짐     (1.16, 0.74) → (0.9, 1.12) @45% → (1, 1)    520ms · decelerate (토큰 long1)
-- 크기 기준점은 꼬끼 발밑 가운데 (70, 160). 감독은 shown·poseSX·poseSY만 쓰고, 꼬끼들이 그 값을 읽어 움직여요
-- 동작 줄이기(idle = 0)면 단계마다 최대 120ms, 먼지는 없어요
-- 처음 한 프레임은 모션 없이 바로 state로 맞춰요 (앱이 처음 연 화면에서 꼬끼가 웅크리지 않게)
-- 바꾸는 도중에 state가 또 바뀌면, 펴짐까지 끝난 뒤 한 번 더 바꿔요 (가장 마지막 값으로)

local COUNT = 5   -- 0 home · 1 wake · 2 success · 3 sleep · 4 sad

local C = {
    squash = 0.22, expand = 0.52, dust = 0.62, reduceMax = 0.12,
    sqX = 1.16, sqY = 0.74, midX = 0.9, midY = 1.12, midAt = 0.45,
    -- 먼지: 지름 8, 노랑(#FFE45C)·흰색 번갈아, 테두리 1px 검정 6%
    dustN = 7, dustR = 4, dustDist = 26, dustRand = 12, dustSquash = 0.7, dustEndScale = 0.3,
    footX = 70, footY = 160, dustLift = 6,
}

type Dot = { dx: number, dy: number, white: boolean }

type Director = {
    stateP: Property<number>?,
    shownP: Property<number>?,
    idleP: Property<number>?,
    speedP: Property<number>?,
    sx: number, sy: number,
    poseXP: Property<number>?,
    kids: { NodeData },
    poseYP: Property<number>?,
    shown: number,
    phase: number,      -- 0 쉼 · 1 웅크림 · 2 펴짐
    pt: number,
    started: boolean,
    dustT: number,
    dots: { Dot },
}

local function clamp(v: number, a: number, b: number): number
    if v < a then return a end
    if v > b then return b end
    return v
end

-- CSS cubic-bezier(x1, y1, x2, y2) — 꼬끼 엔진과 같은 식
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

local function accelerate(p: number): number return bezier(0.5, 0, 0.75, 0, p) end
local function decelerate(p: number): number return bezier(0.2, 0.8, 0.2, 1, p) end

local function target(self: Director): number
    local p = self.stateP
    if p == nil then return self.shown end
    return clamp(math.floor(p.value + 0.5), 0, COUNT - 1)
end

local function reduced(self: Director): boolean
    local p = self.idleP
    return p ~= nil and p.value <= 0
end

local function dur(self: Director, d: number): number
    if reduced(self) then return math.min(d, C.reduceMax) end
    return d
end

-- 보이는 꼬끼와 크기는 ViewModel로 알려 줘요(shown · poseSX · poseSY). 꼬끼들이 이 값을 읽고 스스로 숨거나 웅크려요
local function layout(self: Director)
    local px, py = self.poseXP, self.poseYP
    if px and px.value ~= self.sx then px.value = self.sx end
    if py and py.value ~= self.sy then py.value = self.sy end
    -- 상태별 꼬끼(NestedArtboard): 보이는 것만 제자리(x 0), 나머지는 x 10000. RML에서도 home 말고는 10000에 두어
    -- 에디터에서 재생하지 않아도 Kkokki에 꼬끼가 겹쳐 보이지 않아요
    for i, n in self.kids do
        local x = if i - 1 == self.shown then 0 else 10000
        if n.x ~= x then n.x = x end
    end
end

local function showOnly(self: Director, idx: number)
    self.shown = idx
    local sp = self.shownP
    if sp then sp.value = idx end
end

local function setPose(self: Director, sx: number, sy: number)
    self.sx = sx
    self.sy = sy
end

local function puff(self: Director)
    if reduced(self) then return end
    self.dots = {}
    for i = 0, C.dustN - 1 do
        local a = math.pi * (0.1 + 0.8 * i / 6)
        local dist = C.dustDist + math.random() * C.dustRand
        table.insert(self.dots, { dx = -math.cos(a) * dist, dy = -math.sin(a) * dist * C.dustSquash, white = i % 2 == 1 })
    end
    self.dustT = 0
end

function init(self: Director, context: Context): boolean
    local ab = context:artboard()
    if ab then
        for _, name in { 'home', 'wake', 'success', 'sleep', 'sad' } do
            local n = ab:node(name)
            if n then table.insert(self.kids, n) else print('director: node not found ' .. name) end
        end
    end
    local vm = context:viewModel()
    if vm then
        self.stateP = vm:getNumber('state')
        self.shownP = vm:getNumber('shown')
        self.idleP = vm:getNumber('idle')
        self.speedP = vm:getNumber('speed')
        self.poseXP = vm:getNumber('poseSX')
        self.poseYP = vm:getNumber('poseSY')
    end
    showOnly(self, target(self))
    layout(self)
    return true
end

function advance(self: Director, seconds: number): boolean
    local sp = if self.speedP then self.speedP.value else 1
    local dt = math.min(seconds, 1 / 30) * sp
    local want = target(self)

    if not self.started then
        -- 첫 프레임: 앱이 정해 둔 state로 바로
        self.started = true
        showOnly(self, want)
        setPose(self, 1, 1)
        layout(self)
        return true
    end

    if self.phase == 0 and want ~= self.shown then
        self.phase = 1
        self.pt = 0
    end

    if self.phase == 1 then
        self.pt += dt
        local p = clamp(self.pt / dur(self, C.squash), 0, 1)
        local e = accelerate(p)
        setPose(self, 1 + (C.sqX - 1) * e, 1 + (C.sqY - 1) * e)
        if p >= 1 then
            showOnly(self, target(self))
            puff(self)
            self.phase = 2
            self.pt = 0
        end
    elseif self.phase == 2 then
        self.pt += dt
        local p = clamp(self.pt / dur(self, C.expand), 0, 1)
        local e = decelerate(p)
        local sx, sy
        if e < C.midAt then
            local k = e / C.midAt
            sx = C.sqX + (C.midX - C.sqX) * k
            sy = C.sqY + (C.midY - C.sqY) * k
        else
            local k = (e - C.midAt) / (1 - C.midAt)
            sx = C.midX + (1 - C.midX) * k
            sy = C.midY + (1 - C.midY) * k
        end
        setPose(self, sx, sy)
        if p >= 1 then
            setPose(self, 1, 1)
            self.phase = 0
        end
    end

    layout(self)

    if self.dustT >= 0 then
        self.dustT += dt
        if self.dustT >= C.dust then self.dustT = -1 end
    end
    return true
end

local K = 0.5523
local function circle(path: Path, cx: number, cy: number, r: number)
    local k = r * K
    path:moveTo(Vector.xy(cx + r, cy))
    path:cubicTo(Vector.xy(cx + r, cy + k), Vector.xy(cx + k, cy + r), Vector.xy(cx, cy + r))
    path:cubicTo(Vector.xy(cx - k, cy + r), Vector.xy(cx - r, cy + k), Vector.xy(cx - r, cy))
    path:cubicTo(Vector.xy(cx - r, cy - k), Vector.xy(cx - k, cy - r), Vector.xy(cx, cy - r))
    path:cubicTo(Vector.xy(cx + k, cy - r), Vector.xy(cx + r, cy - k), Vector.xy(cx + r, cy))
    path:close()
end

-- 먼지 퐁: 발밑에서 7개가 위로 부채꼴로 퍼지며 작아지고(1 → 0.3) 사라져요(1 → 0)
function draw(self: Director, renderer: Renderer)
    if self.dustT < 0 then return end
    local e = decelerate(clamp(self.dustT / C.dust, 0, 1))
    local a = 1 - e
    local s = 1 + (C.dustEndScale - 1) * e
    local ox, oy = C.footX, C.footY - C.dustLift
    -- 그린 뒤 같은 프레임에 Path·Paint를 고치면 안 돼서, 점마다 새로 만들어요 (7개 × 620ms 동안만)
    local ringPaint = Paint.with({ style = 'fill', color = Color.rgba(0, 0, 0, math.floor(255 * 0.06 * a)) })
    local yellow = Paint.with({ style = 'fill', color = Color.rgba(255, 228, 92, math.floor(255 * a)) })
    local white = Paint.with({ style = 'fill', color = Color.rgba(255, 255, 255, math.floor(255 * a)) })
    for _, d in self.dots do
        local cx, cy = ox + d.dx * e, oy + d.dy * e
        local ring = Path.new()
        circle(ring, cx, cy, (C.dustR + 1) * s)
        renderer:drawPath(ring, ringPaint)
        local dot = Path.new()
        circle(dot, cx, cy, C.dustR * s)
        renderer:drawPath(dot, if d.white then white else yellow)
    end
end

return function(): Node<Director>
    return {
        stateP = nil, shownP = nil, idleP = nil, speedP = nil,
        sx = 1, sy = 1,
        poseXP = nil, poseYP = nil,
        kids = {},
        shown = 0,
        phase = 0,
        pt = 0,
        started = false,
        dustT = -1,
        dots = {},
        init = init,
        advance = advance,
        draw = draw,
    }
end

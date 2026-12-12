-- FishPlayer: plays <Name>Anim clips (from export_motor_clips.py) on the imported Motor6D fish rigs.
local P = {}
P.__index = P

local function parseList(s)
	local t = {}
	for v in string.gmatch(s, "[^,]+") do t[#t + 1] = tonumber(v) end
	return t
end

local cache = {}
local function load(animModule)
	if cache[animModule] then return cache[animModule] end
	local raw = require(animModule)
	local clips = {}
	for name, c in raw.Clips do
		local cl = { Length = c.Length, Loop = c.Loop, N = c.N, R = {}, P = {}, S = {} }
		for b, s in c.R do cl.R[b] = parseList(s) end
		for b, s in c.P do cl.P[b] = parseList(s) end
		for b, s in c.S do cl.S[b] = parseList(s) end
		clips[name] = cl
	end
	local d = { Fps = raw.Fps, Clips = clips }
	cache[animModule] = d
	return d
end

function P.new(model, animModule)
	local self = setmetatable({}, P)
	self.Model = model
	self.Data = load(animModule)
	self.Joints = {} -- bone name -> {motor, part, c0, c1, size}
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") and m.Part1 then
			self.Joints[m.Part1.Name] = { motor = m, part = m.Part1, c0 = m.C0, c1 = m.C1, size = m.Part1.Size, parent = m.Part0 and m.Part0.Name }
		end
	end
	self.Layers = {} -- {clip, t, w, target, speed}
	return self
end

local function sample(cl, fps, t, list, k, i3)
	-- returns interpolated tuple of size k at time t
	local n = cl.N
	local f = t * fps
	local i0 = math.clamp(math.floor(f), 0, n - 1)
	local i1 = math.min(i0 + 1, n - 1)
	local a = f - math.floor(f)
	if i0 >= n - 1 then a = 0 end
	local o0, o1 = i0 * k, i1 * k
	if k == 3 then
		return list[o0 + 1] + (list[o1 + 1] - list[o0 + 1]) * a,
			list[o0 + 2] + (list[o1 + 2] - list[o0 + 2]) * a,
			list[o0 + 3] + (list[o1 + 3] - list[o0 + 3]) * a
	end
	return list[o0 + 1] + (list[o1 + 1] - list[o0 + 1]) * a
end

function P:Play(name, fade, speed)
	local cl = self.Data.Clips[name]
	if not cl then return end
	for _, l in self.Layers do l.target = 0 end
	table.insert(self.Layers, { name = name, clip = cl, t = 0, w = (fade and fade > 0) and 0 or 1, target = 1, fade = fade or 0.2, speed = speed or 1 })
end

function P:Playing() local l = self.Layers[#self.Layers] return l and l.name, l and l.t, l and l.clip.Length end

function P:Step(dt)
	local fps = self.Data.Fps
	for i = #self.Layers, 1, -1 do
		local l = self.Layers[i]
		l.t += dt * l.speed
		if l.clip.Loop then l.t %= l.clip.Length elseif l.t >= l.clip.Length then l.t = l.clip.Length; l.done = true end
		local rate = dt / math.max(l.fade, 1e-3)
		l.w = l.target > l.w and math.min(l.target, l.w + rate) or math.max(l.target, l.w - rate)
		if l.w <= 0 and l.target == 0 then table.remove(self.Layers, i) end
	end
	-- accumulate per joint (a "Root" track with no part = whole-model offset, read via self.RootCF)
	local scales = {}
	local list = self.Joints
	if not self.JointsPlusRoot then
		self.JointsPlusRoot = {}
		for b, j in self.Joints do self.JointsPlusRoot[b] = j end
		if not self.Joints.Root then self.JointsPlusRoot.Root = { virtual = true } end
	end
	for bone, j in self.JointsPlusRoot do
		local cf, s, wsum = nil, nil, 0
		for _, l in self.Layers do
			if l.w > 0 then
				local r, p, sc = l.clip.R[bone], l.clip.P[bone], l.clip.S[bone]
				local c = CFrame.identity
				if r then c = CFrame.fromEulerAnglesXYZ(sample(l.clip, fps, l.t, r, 3)) end
				if p then local x, y, z = sample(l.clip, fps, l.t, p, 3) c = CFrame.new(x, y, z) * c end
				local sv = sc and sample(l.clip, fps, l.t, sc, 1) or 1
				wsum += l.w
				if not cf then cf, s = c, sv else local a = l.w / wsum cf = cf:Lerp(c, a) s = s + (sv - s) * a end
			end
		end
		if j.virtual then self.RootCF = cf or CFrame.identity else j.motor.Transform = cf or CFrame.identity end
		scales[bone] = s or 1
	end
	-- part scaling (puffer): size by own scale, joint offsets by parent/own scale
	if self.HasScale == nil then
		self.HasScale = false
		for _, c in self.Data.Clips do if next(c.S) then self.HasScale = true end end
	end
	if self.HasScale then
		for bone, j in self.Joints do
			local s, ps = scales[bone] or 1, scales[j.parent] or 1
			if s ~= j.lastS or ps ~= j.lastPS then
				j.lastS, j.lastPS = s, ps
				j.part.Size = j.size * s
				j.motor.C0 = CFrame.new(j.c0.Position * ps) * j.c0.Rotation
				j.motor.C1 = CFrame.new(j.c1.Position * s) * j.c1.Rotation
			end
		end
	end
end

-- Edit-time preview: pose one clip at time t (no blending)
function P:Pose(name, t)
	self.Layers = {}
	self:Play(name, 0)
	self.Layers[1].t = t
	self:Step(0)
end

return P

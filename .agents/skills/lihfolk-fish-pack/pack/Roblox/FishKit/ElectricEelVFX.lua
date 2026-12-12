-- ElectricEelVFX (ModuleScript)
--   local fx = VFX.attach(model, opts)   -- opts.scale (default model:GetScale())
--   fx:SetSwimming(true)   -- tail + anal-fin ribbon trails on, faster bubble trickle, organs pulse quicker
--   fx:Signature(speed)    -- call when the Discharge clip starts: organ charge-up while it coils (0-0.38 s),
--                          -- then at the jolt (0.5 s): white-yellow flash light, lightning beams arcing along the body
--                          -- and out from the flanks, crackle sparks, shock rings, bubble burst; arcs fade by ~1.5 s
--   fx:Destroy()
-- Anchors are Bones found by name (also "<Model>_<Bone>"), else a part with that name: Head, Mouth, Core, Body1..Body8,
-- TailTip, TailEnd, Anal1..Anal7, AnalTip. Every BasePart named Neon_* (Neon_Org1..9, Neon_Pores) becomes Material Neon.
-- Works from a LocalScript on an anchored model moved by CFrame. Built-in rbxasset://textures/particles/* only.
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX

local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	flash = "rbxasset://textures/particles/explosion01_core_main.dds",
}
local VOLT, VOLT_HOT = Color3.fromRGB(255, 224, 58), Color3.fromRGB(255, 250, 200)
local ARC = Color3.fromRGB(200, 236, 255)
local BUBBLE = Color3.fromRGB(190, 236, 255)
local COIL, JOLT, FADE = 0.38, 0.5, 1.5   -- seconds into Discharge

local function ns(a, b) return NumberSequence.new(a, b) end
local function ns3(a, b, c)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) })
end

local function find(model, name)
	local part
	for _, d in model:GetDescendants() do
		if d.Name == name or d.Name:sub(-#name - 1) == "_" .. name then
			if d:IsA("Bone") or d:IsA("Attachment") then return d end
			if d:IsA("BasePart") and not part then part = d end
		end
	end
	return part
end

function VFX:_anchor(name, offset)
	local host = find(self.model, name)
	if not host then return nil end
	if (host:IsA("Bone") or host:IsA("Attachment")) and not offset then return host end
	local a = Instance.new(host:IsA("Bone") and "Bone" or "Attachment")
	a.Name = "VFX_" .. name
	a.Position = (offset or Vector3.zero) * self.s
	a.Parent = host
	table.insert(self.made, a)
	return a
end

function VFX:_add(class, parent, props)
	if not parent then return nil end
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	table.insert(self.made, o)
	return o
end

function VFX:_trail(a0, a1, color, life, transp)
	if not (a0 and a1) then return end
	local t = self:_add("Trail", a0, { Attachment0 = a0, Attachment1 = a1, Color = color, LightEmission = 0.8, LightInfluence = 0.2,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, transp), NumberSequenceKeypoint.new(1, 1) }),
		WidthScale = ns(1, 0.1), Lifetime = life, MinLength = 0.03, FaceCamera = true, Enabled = false })
	table.insert(self.trails, t)
	return t
end

-- a lightning Beam between two attachments: high CurveSize jitter re-rolled each frame while it is live
function VFX:_arc(a0, a1, width)
	if not (a0 and a1) then return end
	local b = self:_add("Beam", a0, { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(VOLT_HOT, ARC),
		LightEmission = 1, LightInfluence = 0, FaceCamera = true, Segments = 12, Width0 = width * self.s, Width1 = width * 0.5 * self.s,
		Transparency = ns(0, 0.2), Enabled = false })
	table.insert(self.arcs, b)
	return b
end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, arcs = {}, sparks = {}, conns = {}, neon = {},
		alive = true, swimming = false, charge = 0, boost = 0, live = 0, t = 0 }, VFX)
	self.s = opts.scale or (model:IsA("Model") and model:GetScale() or 1)
	local s = self.s
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.neon[d] = { d.Material, d.Transparency }
			d.Material = Enum.Material.Neon
		end
	end
	local head, mouth, core = self:_anchor("Head"), self:_anchor("Mouth"), self:_anchor("Core", Vector3.zero)

	-- organ glow light (breathes; spikes on Discharge)
	self.light = self:_add("PointLight", core, { Color = VOLT, Range = 8 * s, Brightness = 0.6, Shadows = false })

	-- swim trails: tail tip ribbon and the end of the anal-fin ribbon
	self:_trail(self:_anchor("TailTip"), self:_anchor("TailEnd"), ColorSequence.new(VOLT, Color3.fromRGB(120, 140, 40)), 0.4, 0.5)
	self:_trail(self:_anchor("Anal5"), self:_anchor("AnalTip"), ColorSequence.new(VOLT_HOT, VOLT), 0.3, 0.6)

	-- bubbles: slow trickle from the mouth + an occasional burst
	local bub = { Texture = TEX.glow, Color = ColorSequence.new(BUBBLE), LightEmission = 0.3, LightInfluence = 0.6,
		Size = ns(0.08 * s, 0.24 * s), Transparency = ns3(0.25, 0.35, 1), Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(0.6 * s, 1.4 * s), Acceleration = Vector3.new(0, 2.5 * s, 0), SpreadAngle = Vector2.new(25, 25),
		Drag = 0.6, EmissionDirection = Enum.NormalId.Top, Rate = 0.8 }
	self.trickle = self:_add("ParticleEmitter", mouth or head, bub)
	bub.Rate = 0; bub.Speed = NumberRange.new(1.5 * s, 3.5 * s); bub.SpreadAngle = Vector2.new(80, 80)
	self.burst = self:_add("ParticleEmitter", core or head, bub)
	self.burst:Emit(6)

	-- idle static: a few faint sparks crawling along the organ bands
	local body = {}
	for i = 1, 8 do body[i] = self:_anchor("Body" .. i) end
	body[9] = self:_anchor("TailTip"); body[10] = self:_anchor("TailEnd")
	for i = 2, 8, 2 do
		local e = self:_add("ParticleEmitter", body[i], { Texture = TEX.spark, Color = ColorSequence.new(VOLT_HOT, VOLT),
			LightEmission = 1, LightInfluence = 0, Size = ns(0.35 * s, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.15, 0.3),
			Rate = 0.6, Speed = NumberRange.new(1 * s, 3 * s), SpreadAngle = Vector2.new(180, 180), Drag = 4 })
		if e then table.insert(self.sparks, e) end
	end

	-- Discharge pieces (fired by Signature)
	for i = 1, 8 do self:_arc(body[i], body[i + 2], 0.35) end                     -- arcs leaping down the body
	for i = 2, 8, 2 do                                                              -- arcs out from the flanks
		local side = (i % 4 == 0) and 1 or -1
		self:_arc(body[i], self:_anchor("Body" .. i, Vector3.new(side * 3.2, 1.6, 0.5)), 0.3)
		self:_arc(body[i], self:_anchor("Body" .. i, Vector3.new(-side * 2.6, -1.4, -0.4)), 0.25)
	end
	self.flash = self:_add("ParticleEmitter", core, { Texture = TEX.flash, Color = ColorSequence.new(VOLT_HOT, VOLT),
		LightEmission = 1, LightInfluence = 0, Size = ns3(4 * s, 14 * s, 18 * s), Transparency = ns(0.1, 1),
		Lifetime = NumberRange.new(0.35), Rate = 0, Speed = NumberRange.new(0), ZOffset = 1 })
	self.shock = self:_add("ParticleEmitter", core, { Texture = TEX.ring, Color = ColorSequence.new(ARC, VOLT),
		LightEmission = 1, LightInfluence = 0, Size = ns(1 * s, 16 * s), Transparency = ns(0.15, 1),
		Lifetime = NumberRange.new(0.4, 0.55), Rate = 0, Speed = NumberRange.new(0), ZOffset = 0.5 })
	self.crackle = self:_add("ParticleEmitter", core, { Texture = TEX.spark, Color = ColorSequence.new(VOLT_HOT, ARC),
		LightEmission = 1, LightInfluence = 0, Size = ns(0.7 * s, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.2, 0.45),
		Rate = 0, Speed = NumberRange.new(8 * s, 18 * s), SpreadAngle = Vector2.new(180, 180), Drag = 5 })

	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 1.6)
		local pulse = 0.5 + 0.5 * math.sin(self.t * (self.swimming and 5 or 2.5))
		if self.light then
			self.light.Brightness = 0.5 + 0.4 * pulse + 2.5 * self.charge + 9 * self.boost
			self.light.Range = (8 + 10 * self.boost) * s
		end
		local arcsOn = self.live > 0
		for _, b in self.arcs do
			b.Enabled = arcsOn and math.random() < 0.8          -- flicker
			if b.Enabled then
				b.CurveSize0 = (math.random() - 0.5) * 6 * s
				b.CurveSize1 = (math.random() - 0.5) * 6 * s
			end
		end
		self.live = math.max(0, self.live - dt)
	end))
	task.spawn(function()
		while self.alive do
			task.wait(3 + math.random() * 3)
			if self.alive and self.burst then self.burst:Emit(3 + math.random(3)) end
		end
	end)
	return self
end

function VFX:SetSwimming(on)
	self.swimming = on
	for _, t in self.trails do t.Enabled = on end
	if self.trickle then self.trickle.Rate = on and 2 or 0.8 end
end

function VFX:Signature(speed)
	speed = speed or 1
	-- charge: organs brighten and sparks quicken while it coils
	task.spawn(function()
		local t0 = os.clock()
		while self.alive and os.clock() - t0 < COIL / speed do
			self.charge = (os.clock() - t0) / (COIL / speed)
			for _, e in self.sparks do e.Rate = 2 + 10 * self.charge end
			task.wait()
		end
	end)
	task.delay(JOLT / speed, function()
		if not self.alive then return end
		self.charge, self.boost, self.live = 0, 1, (FADE - JOLT) / speed
		if self.flash then self.flash:Emit(2) end
		if self.shock then self.shock:Emit(3) end
		if self.crackle then self.crackle:Emit(30) end
		if self.burst then self.burst:Emit(14) end
	end)
	task.delay(0.9 / speed, function()
		if not self.alive then return end
		self.boost = math.max(self.boost, 0.6)
		if self.crackle then self.crackle:Emit(14) end
		if self.shock then self.shock:Emit(1) end
	end)
	task.delay(FADE / speed, function()
		if not self.alive then return end
		for _, e in self.sparks do e.Rate = 0.6 end
	end)
end

function VFX:Destroy()
	self.alive = false
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for part, m in self.neon do if part.Parent then part.Material = m[1] end end
	table.clear(self.neon)
	for i = #self.made, 1, -1 do
		local o = self.made[i]
		if o and o.Parent then o:Destroy() end
	end
	table.clear(self.made); table.clear(self.trails); table.clear(self.arcs); table.clear(self.sparks)
end

return VFX

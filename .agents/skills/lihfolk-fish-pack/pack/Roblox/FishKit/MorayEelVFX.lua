-- MorayEelVFX (ModuleScript)
--   local fx = VFX.attach(model, opts)   -- opts.scale (default model:GetScale())
--   fx:SetSwimming(true)   -- dorsal / anal fin-tip + tail trails on, faster gill bubble trickle
--   fx:Signature(speed)    -- call when the DoubleBite clip starts: eyes flare as it draws back, then on each bite
--                          -- (0.54 s and 1.04 s, when the inner jaw shoots out) a green shock ring, white fang glints,
--                          -- a water-smoke puff and a bubble burst at the mouth; the second bite is bigger
--   fx:Destroy()
-- Anchors are Bones found by name (also "<Model>_<Bone>"), else a part with that name: Mouth, Pharynx, EyeL, EyeR,
-- GillL, GillR, DorsalTip, AnalTip, TailEnd. Every BasePart named Neon_* (Neon_Eyes) becomes Material Neon.
-- Works from a LocalScript on an anchored model moved by CFrame. Built-in rbxasset://textures/particles/* only.
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX

local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
}
local GREEN, PALE = Color3.fromRGB(92, 255, 122), Color3.fromRGB(215, 255, 220)
local LIME, EMERALD = Color3.fromRGB(111, 184, 58), Color3.fromRGB(24, 116, 66)
local BUBBLE = Color3.fromRGB(190, 236, 255)
local REAR, BITE1, BITE2 = 0.2, 0.54, 1.04   -- seconds into DoubleBite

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
	local t = self:_add("Trail", a0, { Attachment0 = a0, Attachment1 = a1, Color = color, LightEmission = 0.7, LightInfluence = 0.3,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, transp), NumberSequenceKeypoint.new(1, 1) }),
		WidthScale = ns(1, 0.1), Lifetime = life, MinLength = 0.03, FaceCamera = true, Enabled = false })
	table.insert(self.trails, t)
	return t
end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, lights = {}, conns = {}, neon = {}, gills = {},
		alive = true, boost = 0, t = 0 }, VFX)
	self.s = opts.scale or (model:IsA("Model") and model:GetScale() or 1)
	local s = self.s
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.neon[d] = d.Material
			d.Material = Enum.Material.Neon
		end
	end
	local mouth = self:_anchor("Mouth")
	local fangs = self:_anchor("Pharynx") or mouth

	-- glowing green eyes: light + soft halo
	for _, side in { "EyeL", "EyeR" } do
		local eye = self:_anchor(side)
		if eye then
			table.insert(self.lights, self:_add("PointLight", eye, { Color = GREEN, Range = 4 * s, Brightness = 1, Shadows = false }))
			self:_add("ParticleEmitter", eye, { Texture = TEX.glow, Color = ColorSequence.new(PALE, GREEN), LightEmission = 1, LightInfluence = 0,
				Size = ns(0.4 * s, 0.55 * s), Transparency = ns3(0.55, 0.4, 1), Lifetime = NumberRange.new(0.25), Rate = 8,
				Speed = NumberRange.new(0), LockedToPart = true, ZOffset = 0.5 })
		end
	end

	-- swim trails: dorsal + anal fin ends and the tail tip
	local tail = self:_anchor("TailEnd")
	self:_trail(self:_anchor("DorsalTip"), tail, ColorSequence.new(LIME, EMERALD), 0.35, 0.5)
	self:_trail(self:_anchor("AnalTip"), tail, ColorSequence.new(LIME, EMERALD), 0.35, 0.5)

	-- bubbles: slow trickle from the gill pores, bursts from the mouth
	local bub = { Texture = TEX.glow, Color = ColorSequence.new(BUBBLE), LightEmission = 0.3, LightInfluence = 0.6,
		Size = ns(0.08 * s, 0.24 * s), Transparency = ns3(0.25, 0.35, 1), Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(0.6 * s, 1.4 * s), Acceleration = Vector3.new(0, 2.5 * s, 0), SpreadAngle = Vector2.new(25, 25),
		Drag = 0.6, EmissionDirection = Enum.NormalId.Top, Rate = 0.6 }
	for _, g in { "GillL", "GillR" } do
		local e = self:_add("ParticleEmitter", self:_anchor(g), bub)
		if e then table.insert(self.gills, e) end
	end
	bub.Rate = 0; bub.Speed = NumberRange.new(1.5 * s, 3.5 * s); bub.SpreadAngle = Vector2.new(70, 70)
	self.burst = self:_add("ParticleEmitter", mouth, bub)
	if self.burst then self.burst:Emit(6) end

	-- DoubleBite pieces (Rate 0, fired by Signature)
	self.shock = self:_add("ParticleEmitter", fangs, { Texture = TEX.ring, Color = ColorSequence.new(PALE, GREEN), LightEmission = 1, LightInfluence = 0,
		Size = ns(0.3 * s, 3.2 * s), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.28, 0.4), Rate = 0, Speed = NumberRange.new(0), ZOffset = 1 })
	self.glint = self:_add("ParticleEmitter", fangs, { Texture = TEX.spark, Color = ColorSequence.new(Color3.new(1, 1, 1), PALE), LightEmission = 1,
		LightInfluence = 0, Size = ns(0.45 * s, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.15, 0.35), Rate = 0,
		Speed = NumberRange.new(3 * s, 8 * s), SpreadAngle = Vector2.new(70, 70), Drag = 6, EmissionDirection = Enum.NormalId.Front })
	self.puff = self:_add("ParticleEmitter", mouth, { Texture = TEX.smoke, Color = ColorSequence.new(Color3.fromRGB(215, 245, 230)), LightEmission = 0.2,
		LightInfluence = 0.6, Size = ns3(0.3 * s, 0.9 * s, 1.3 * s), Transparency = ns3(0.5, 0.7, 1), Lifetime = NumberRange.new(0.35, 0.6), Rate = 0,
		Speed = NumberRange.new(2 * s, 4 * s), SpreadAngle = Vector2.new(55, 55), Drag = 5, RotSpeed = NumberRange.new(-120, 120),
		Rotation = NumberRange.new(0, 360) })

	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 2.2)
		for _, l in self.lights do
			l.Brightness = 0.9 + 0.25 * math.sin(self.t * 2.4) + 4 * self.boost
			l.Range = (4 + 3 * self.boost) * s
		end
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
	for _, t in self.trails do t.Enabled = on end
	for _, e in self.gills do e.Rate = on and 1.6 or 0.6 end
end

function VFX:_bite(k)
	if not self.alive then return end
	self.boost = math.max(self.boost, 0.6 * k)
	if self.shock then self.shock:Emit(k > 1 and 2 or 1) end
	if self.glint then self.glint:Emit(math.floor(10 * k)) end
	if self.puff then self.puff:Emit(math.floor(5 * k)) end
	if self.burst then self.burst:Emit(math.floor(6 * k)) end
end

function VFX:Signature(speed)
	speed = speed or 1
	task.delay(REAR / speed, function() if self.alive then self.boost = math.max(self.boost, 0.5) end end)
	task.delay(BITE1 / speed, function() self:_bite(1) end)
	task.delay(BITE2 / speed, function() self:_bite(1.6) end)
end

function VFX:Destroy()
	self.alive = false
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for part, m in self.neon do if part.Parent then part.Material = m end end
	table.clear(self.neon)
	for i = #self.made, 1, -1 do
		local o = self.made[i]
		if o and o.Parent then o:Destroy() end
	end
	table.clear(self.made); table.clear(self.trails); table.clear(self.lights); table.clear(self.gills)
end

return VFX

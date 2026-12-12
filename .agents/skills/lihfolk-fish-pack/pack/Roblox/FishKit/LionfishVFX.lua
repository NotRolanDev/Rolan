-- LionfishVFX (ModuleScript)
--   local fx = VFX.attach(model, opts)   -- opts.scale (default model:GetScale())
--   fx:SetSwimming(true)   -- ribbons off the outer fan rays + tail, faster bubble trickle
--   fx:Signature(speed)    -- call when the SpineFlare clip starts: spine tips dim while the crown folds (0-0.47 s),
--                          -- then at the snap (0.53 s) a toxic purple pulse: tip bursts, venom ring, mist motes,
--                          -- lights flare; tips keep leaking venom through the hold, fade at 1.5 s
--   fx:Destroy()
-- Anchors by name: Bones Spine1..Spine9 (tips = bone end) / PecL1 PecL5 PecR1 PecR5 / BubbleMouth / TailTop / TailBot / Head
-- (also "<Model>_<Bone>"), else the matching part. Neon_Spines (and any Neon_* part) is set to Material Neon.
-- Works on an anchored model moved by CFrame (LocalScript). Built-in rbxasset://textures/particles/* only.
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX

local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
}
local VENOM, PALE = Color3.fromRGB(165, 44, 255), Color3.fromRGB(236, 200, 255)
local CREAM, RED, BUBBLE = Color3.fromRGB(255, 241, 220), Color3.fromRGB(232, 38, 42), Color3.fromRGB(200, 236, 255)
local SPINE_LEN = { 1.09, 1.49, 1.68, 1.75, 1.65, 1.49, 1.29, 1.06, 0.83 } -- studs at scale 1 (bone end = glowing tip)
local RAY_LEN = { 1.09, 1.35, 1.49, 1.39, 1.12 }
local FOLD, SNAP, FADE = 0.0, 0.5333, 1.5 -- SpineFlare timing (s)

local function ns(a, b) return NumberSequence.new(a, b) end
local function ns3(a, b, c)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) })
end

local function find(model, name)
	local part
	for _, d in model:GetDescendants() do
		if d.Name == name or d.Name:sub(-#name - 1) == "_" .. name then
			if d:IsA("Bone") then return d end
			if d:IsA("BasePart") and not part then part = d end
		end
	end
	return part
end

function VFX:_anchor(name, offset)
	local host = find(self.model, name)
	if not host then return nil end
	if host:IsA("Bone") and not offset then return host end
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

function VFX:_trail(a0, a1, color, life, transp, list)
	if not (a0 and a1) then return end
	local t = self:_add("Trail", a0, { Attachment0 = a0, Attachment1 = a1, Color = color, LightEmission = 0.8, LightInfluence = 0.2,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, transp), NumberSequenceKeypoint.new(1, 1) }),
		WidthScale = ns(1, 0.1), Lifetime = life, MinLength = 0.03, FaceCamera = true, Enabled = false })
	table.insert(list or self.trails, t)
	return t
end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, lights = {}, conns = {}, neon = {}, tips = {}, alive = true }, VFX)
	self.s = opts.scale or (model:IsA("Model") and model:GetScale() or 1)
	local s = self.s
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.neon[d] = d.Material
			d.Material = Enum.Material.Neon
		end
	end
	local mouth = self:_anchor("BubbleMouth")

	-- venom tips: faint idle glow on every spine tip, burst + drip emitters for the Signature, 3 lights on the crown
	for k, L in SPINE_LEN do
		local tip = self:_anchor("Spine" .. k, Vector3.new(0, L, 0))
		if tip then
			local idle = self:_add("ParticleEmitter", tip, { Texture = TEX.glow, Color = ColorSequence.new(PALE, VENOM), LightEmission = 1,
				LightInfluence = 0, Size = ns(0.16 * s, 0.24 * s), Transparency = ns3(0.6, 0.45, 1), Lifetime = NumberRange.new(0.3),
				Rate = 5, Speed = NumberRange.new(0), LockedToPart = true, ZOffset = 0.3 })
			local burst = self:_add("ParticleEmitter", tip, { Texture = TEX.spark, Color = ColorSequence.new(PALE, VENOM), LightEmission = 1,
				LightInfluence = 0, Size = ns(0.25 * s, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.25, 0.5), Rate = 0,
				Speed = NumberRange.new(1.5 * s, 3.5 * s), SpreadAngle = Vector2.new(60, 60), Drag = 4, EmissionDirection = Enum.NormalId.Top,
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-300, 300) })
			local drip = self:_add("ParticleEmitter", tip, { Texture = TEX.smoke, Color = ColorSequence.new(VENOM), LightEmission = 0.7,
				LightInfluence = 0.2, Size = ns3(0.06 * s, 0.2 * s, 0.3 * s), Transparency = ns3(0.4, 0.6, 1), Lifetime = NumberRange.new(0.8, 1.3),
				Rate = 0, Speed = NumberRange.new(0.1 * s, 0.3 * s), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 0.4 * s, 0),
				Drag = 1.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60) })
			table.insert(self.tips, { idle = idle, burst = burst, drip = drip })
			if k == 2 or k == 5 or k == 8 then
				table.insert(self.lights, self:_add("PointLight", tip, { Color = VENOM, Range = 3 * s, Brightness = 0.8, Shadows = false }))
			end
		end
	end

	-- venom shock ring + mist, centred over the crown
	local crown = self:_anchor("Spine5", Vector3.new(0, 0.6, 0))
	self.ring = self:_add("ParticleEmitter", crown, { Texture = TEX.ring, Color = ColorSequence.new(PALE, VENOM), LightEmission = 1, LightInfluence = 0,
		Size = ns(0.4 * s, 4.2 * s), Transparency = ns(0.15, 1), Lifetime = NumberRange.new(0.35, 0.45), Rate = 0, Speed = NumberRange.new(0), ZOffset = 1 })
	self.mist = self:_add("ParticleEmitter", crown, { Texture = TEX.smoke, Color = ColorSequence.new(VENOM, Color3.fromRGB(80, 20, 140)), LightEmission = 0.5,
		LightInfluence = 0.3, Size = ns3(0.3 * s, 1.1 * s, 1.5 * s), Transparency = ns3(0.55, 0.75, 1), Lifetime = NumberRange.new(0.8, 1.4), Rate = 0,
		Speed = NumberRange.new(0.6 * s, 1.6 * s), SpreadAngle = Vector2.new(180, 180), Drag = 3, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-45, 45) })

	-- swim ribbons: the outer rays of each fan (cream -> red) + the tail edge
	for _, side in { "L", "R" } do
		for _, i in { 1, 5 } do
			local bn = "Pec" .. side .. i
			self:_trail(self:_anchor(bn, Vector3.new(0, RAY_LEN[i] - 0.12, 0)), self:_anchor(bn, Vector3.new(0, RAY_LEN[i], 0)),
				ColorSequence.new(CREAM, RED), 0.3, 0.45)
		end
	end
	self:_trail(self:_anchor("TailTop"), self:_anchor("TailBot"), ColorSequence.new(RED, CREAM), 0.25, 0.7)

	-- bubbles: slow trickle from the mouth + bursts
	local bub = { Texture = TEX.glow, Color = ColorSequence.new(BUBBLE), LightEmission = 0.3, LightInfluence = 0.6,
		Size = ns(0.06 * s, 0.16 * s), Transparency = ns3(0.25, 0.35, 1), Lifetime = NumberRange.new(1.3, 2.4),
		Speed = NumberRange.new(0.4 * s, 0.9 * s), Acceleration = Vector3.new(0, 1.8 * s, 0), SpreadAngle = Vector2.new(25, 25),
		Drag = 1.2, EmissionDirection = Enum.NormalId.Top, Rate = 0.9 }
	self.trickle = self:_add("ParticleEmitter", mouth, bub)
	bub.Rate = 0; bub.Speed = NumberRange.new(1 * s, 2.4 * s); bub.SpreadAngle = Vector2.new(60, 60)
	self.burst = self:_add("ParticleEmitter", mouth, bub)

	self.boost, self.dim, self.t = 0, 0, 0
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 1.2)
		local k = 1 - self.dim
		for _, l in self.lights do
			l.Brightness = (0.7 + 0.25 * math.sin(self.t * 3)) * k + 4 * self.boost
			l.Range = (3 + 4 * self.boost) * s
		end
	end))
	task.spawn(function()
		while self.alive do
			task.wait(3 + math.random() * 3)
			if self.alive and self.burst then self.burst:Emit(3 + math.random(4)) end
		end
	end)
	if self.burst then self.burst:Emit(5) end
	return self
end

function VFX:SetSwimming(on)
	self.swimming = on
	for _, t in self.trails do t.Enabled = on end
	if self.trickle then self.trickle.Rate = on and 2.5 or 0.9 end
end

-- SpineFlare: tips dim as the crown folds back, then a venom pulse at the snap and dripping through the hold
function VFX:Signature(speed)
	speed = speed or 1
	local token = {}
	self.sigToken = token
	local function live() return self.alive and self.sigToken == token end
	task.delay(FOLD / speed, function()
		if not live() then return end
		self.dim = 0.7
		for _, t in self.tips do t.idle.Rate = 1 end
	end)
	task.delay(SNAP / speed, function()
		if not live() then return end
		self.dim, self.boost = 0, 1
		for _, t in self.tips do t.idle.Rate = 14; t.burst:Emit(8); t.drip.Rate = 3 end
		if self.ring then self.ring:Emit(2) end
		if self.mist then self.mist:Emit(10) end
		if self.burst then self.burst:Emit(8) end
	end)
	task.delay(FADE / speed, function()
		if not live() then return end
		for _, t in self.tips do t.idle.Rate = 5; t.drip.Rate = 0 end
	end)
end

function VFX:Destroy()
	self.alive = false
	self.sigToken = nil
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for part, m in self.neon do if part.Parent then part.Material = m end end
	table.clear(self.neon)
	for i = #self.made, 1, -1 do
		local o = self.made[i]
		if o and o.Parent then o:Destroy() end
	end
	table.clear(self.made); table.clear(self.trails); table.clear(self.lights); table.clear(self.tips)
end

return VFX

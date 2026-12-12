-- StingrayVFX (ModuleScript)
--   local fx = VFX.attach(model, opts)   -- opts.scale (default model:GetScale())
--   fx:SetSwimming(true)   -- disc-rim ripple trails + tail-whip trail on, faster bubble trickle
--   fx:Signature(speed)    -- call when the Sting clip starts: venom charge on the barb while the tail arcs over,
--                          -- at the stab: green venom spray + shock ring + flash, sand puff off the rim, bubble burst
--   fx:Destroy()
-- Anchors are found by bone name: Head / Jaw / Body1 / Stinger / Tail4 / Disc3Out.L / Disc3Out.R / Disc5Out.L / Disc5Out.R
-- (also "<Model>_<Bone>"), a Bone if the model is skinned, else the matching part.
-- Every BasePart named Neon_* (Neon_Barb) is set to Material Neon. Works on an anchored model moved by CFrame (LocalScript).
-- Built-in rbxasset://textures/particles/* textures and plain colours only.
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX

local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
}
local VENOM, VENOM2 = Color3.fromRGB(125, 255, 60), Color3.fromRGB(196, 255, 90)
local BUBBLE, SAND = Color3.fromRGB(190, 236, 255), Color3.fromRGB(214, 170, 110)
local BLUE = Color3.fromRGB(95, 208, 255)
local CURL = 0.3333   -- seconds into Sting: the tail starts arcing over the back
local STAB = 0.8      -- seconds into Sting: the barb stabs forward
local LENGTH = 2.0

local function ns(a, b) return NumberSequence.new(a, b) end
local function ns3(a, b, c)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) })
end

local function find(model, name)
	local part
	for _, d in model:GetDescendants() do
		if d.Name == name or d.Name:sub(-#name - 1) == "_" .. name then
			if d:IsA("Bone") then return d end
			if d:IsA("BasePart") and not part and d.Name:sub(1, 5) ~= "Neon_" then part = d end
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
	local t = self:_add("Trail", a0, { Attachment0 = a0, Attachment1 = a1, Color = color, LightEmission = 0.7, LightInfluence = 0.3,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, transp), NumberSequenceKeypoint.new(1, 1) }),
		WidthScale = ns(1, 0.1), Lifetime = life, MinLength = 0.03, FaceCamera = true, Enabled = false })
	table.insert(list or self.trails, t)
	return t
end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, streaks = {}, lights = {}, conns = {}, neon = {}, alive = true }, VFX)
	self.s = opts.scale or (model:IsA("Model") and model:GetScale() or 1)
	local s = self.s
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.neon[d] = d.Material
			d.Material = Enum.Material.Neon
		end
	end
	local barb = self:_anchor("Stinger")
	local mouth = self:_anchor("Jaw") or self:_anchor("Head")

	-- venom barb: green light + faint dripping glow
	if barb then
		self.barbLight = self:_add("PointLight", barb, { Color = VENOM, Range = 5 * s, Brightness = 1.2, Shadows = false })
		table.insert(self.lights, self.barbLight)
		self.drip = self:_add("ParticleEmitter", barb, { Texture = TEX.glow, Color = ColorSequence.new(VENOM2, VENOM), LightEmission = 1, LightInfluence = 0,
			Size = ns3(0.12 * s, 0.22 * s, 0), Transparency = ns3(0.3, 0.4, 1), Lifetime = NumberRange.new(0.6, 1.1), Rate = 3,
			Speed = NumberRange.new(0.1 * s, 0.4 * s), Acceleration = Vector3.new(0, -1.2 * s, 0), SpreadAngle = Vector2.new(30, 30) })
	end

	-- swim trails: two outer rim sectors per side (sand -> blue ripple) + the tail whip (dark -> venom)
	for _, side in { "L", "R" } do
		for _, k in { 3, 5 } do
			local bn = ("Disc%dOut.%s"):format(k, side)
			self:_trail(self:_anchor(bn, Vector3.new(0, 0.12, 0)), self:_anchor(bn, Vector3.new(0, -0.12, 0)), ColorSequence.new(SAND, BLUE), 0.35, 0.45)
		end
	end
	self:_trail(self:_anchor("Tail4", Vector3.new(0, 0.1, 0)), self:_anchor("Tail4", Vector3.new(0, -0.1, 0)), ColorSequence.new(SAND, VENOM), 0.3, 0.5)
	-- venom streak off the barb tip (Signature only)
	self:_trail(barb, self:_anchor("Stinger", Vector3.new(0, 0.15, 0)), ColorSequence.new(VENOM2, VENOM), 0.4, 0.05, self.streaks)

	-- bubbles: slow trickle from the spiracles on the head, small bursts from the mouth
	local bub = { Texture = TEX.glow, Color = ColorSequence.new(BUBBLE), LightEmission = 0.3, LightInfluence = 0.6,
		Size = ns(0.08 * s, 0.24 * s), Transparency = ns3(0.25, 0.35, 1), Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(0.6 * s, 1.4 * s), Acceleration = Vector3.new(0, 2.5 * s, 0), SpreadAngle = Vector2.new(25, 25),
		Drag = 0.6, EmissionDirection = Enum.NormalId.Top, Rate = 0.8 }
	self.spiracle = self:_add("ParticleEmitter", self:_anchor("Head"), bub)
	bub.Rate = 0; bub.Speed = NumberRange.new(1.5 * s, 3.5 * s); bub.SpreadAngle = Vector2.new(70, 70)
	self.burst = self:_add("ParticleEmitter", mouth, bub)

	-- Sting pieces (Rate 0, fired by Signature)
	self.charge = self:_add("ParticleEmitter", barb, { Texture = TEX.glow, Color = ColorSequence.new(VENOM), LightEmission = 1, LightInfluence = 0,
		Size = ns3(0.2 * s, 1.2 * s, 0.4 * s), Transparency = ns3(0.6, 0.3, 1), Lifetime = NumberRange.new(0.45), Rate = 0, Speed = NumberRange.new(0), LockedToPart = true })
	self.spray = self:_add("ParticleEmitter", barb, { Texture = TEX.spark, Color = ColorSequence.new(VENOM2, VENOM), LightEmission = 1, LightInfluence = 0,
		Size = ns3(0.35 * s, 0.25 * s, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.35, 0.7), Rate = 0,
		Speed = NumberRange.new(5 * s, 11 * s), SpreadAngle = Vector2.new(45, 45), Drag = 5, Acceleration = Vector3.new(0, -3 * s, 0),
		EmissionDirection = Enum.NormalId.Front })
	self.shock = self:_add("ParticleEmitter", barb, { Texture = TEX.ring, Color = ColorSequence.new(VENOM2, VENOM), LightEmission = 1, LightInfluence = 0,
		Size = ns(0.3 * s, 3.2 * s), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.3, 0.42), Rate = 0, Speed = NumberRange.new(0), ZOffset = 1 })
	self.puff = self:_add("ParticleEmitter", self:_anchor("Body1"), { Texture = TEX.smoke, Color = ColorSequence.new(SAND), LightEmission = 0, LightInfluence = 1,
		Size = ns3(0.6 * s, 1.6 * s, 2.2 * s), Transparency = ns3(0.55, 0.75, 1), Lifetime = NumberRange.new(0.8, 1.3), Rate = 0,
		Speed = NumberRange.new(2 * s, 4 * s), SpreadAngle = Vector2.new(180, 20), Drag = 3, RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360) })

	self.boost, self.t = 0, 0
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 2)
		for _, l in self.lights do
			l.Brightness = 1.1 + 0.3 * math.sin(self.t * 2.4) + 5 * self.boost
			l.Range = (5 + 5 * self.boost) * s
		end
	end))
	task.spawn(function()
		while self.alive do
			task.wait(3 + math.random() * 3)
			if self.alive and self.burst then self.burst:Emit(4 + math.random(4)) end
		end
	end)
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
	if self.spiracle then self.spiracle.Rate = on and 2 or 0.8 end
end

function VFX:Signature(speed)
	speed = speed or 1
	if self.puff then self.puff:Emit(6) end
	task.delay(CURL / speed, function()
		if not self.alive then return end
		self.boost = 0.4
		if self.charge then self.charge:Emit(3) end
		for _, t in self.streaks do t.Enabled = true end
	end)
	task.delay(STAB / speed, function()
		if not self.alive then return end
		self.boost = 1
		if self.spray then self.spray:Emit(28) end
		if self.shock then self.shock:Emit(2) end
		if self.burst then self.burst:Emit(10) end
	end)
	task.delay((STAB + 0.45) / speed, function()
		if not self.alive then return end
		for _, t in self.streaks do t.Enabled = false end
	end)
	task.delay(LENGTH / speed, function()
		if self.alive and self.drip then self.drip:Emit(4) end
	end)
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
	table.clear(self.made); table.clear(self.trails); table.clear(self.streaks); table.clear(self.lights)
end

return VFX

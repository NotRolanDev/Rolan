-- FlyingFishVFX (ModuleScript)
--   local fx = VFX.attach(model, opts)   -- opts.scale (default model:GetScale())
--   fx:SetSwimming(true)   -- tail-lobe trail on, faster bubble trickle
--   fx:Signature(speed)    -- call when the Glide clip starts: tail-scull froth, then at the wing snap: cyan burst + ring,
--                          -- veins flare, long wing-tip trails + sky motes for the glide; they fade as the wings fold
--   fx:Destroy()
-- Anchors are found by bone name: Head / Jaw / Body1 / TailFin / Wing2.L / Wing2.R (also "<Model>_<Bone>"),
-- a Bone if the model is skinned, else the matching part.
-- Every BasePart named Neon_* (Neon_WingVeins_*) is set to Material Neon. Works on an anchored model moved by CFrame (LocalScript).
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
local SKY, PALE = Color3.fromRGB(60, 242, 255), Color3.fromRGB(215, 250, 255)
local BUBBLE, COBALT = Color3.fromRGB(190, 236, 255), Color3.fromRGB(70, 140, 255)
local SCULL = 0.2      -- seconds into Glide: tail starts sculling hard
local SNAP = 0.7333    -- seconds into Glide: wings snap open
local FOLD = 1.5333    -- seconds into Glide: wings start folding back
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
	local t = self:_add("Trail", a0, { Attachment0 = a0, Attachment1 = a1, Color = color, LightEmission = 0.9, LightInfluence = 0.2,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, transp), NumberSequenceKeypoint.new(1, 1) }),
		WidthScale = ns(1, 0.1), Lifetime = life, MinLength = 0.02, FaceCamera = true, Enabled = false })
	table.insert(list or self.trails, t)
	return t
end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, glideTrails = {}, lights = {}, conns = {}, neon = {}, alive = true }, VFX)
	self.s = opts.scale or (model:IsA("Model") and model:GetScale() or 1)
	local s = self.s
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.neon[d] = { d.Material, d.Color }
			d.Material = Enum.Material.Neon
		end
	end
	local mouth = self:_anchor("Jaw") or self:_anchor("Head")
	local tail = self:_anchor("TailFin")
	local body = self:_anchor("Body1")

	-- soft sky glow under the wings
	if body then
		self.light = self:_add("PointLight", body, { Color = SKY, Range = 4 * s, Brightness = 0.8, Shadows = false })
		table.insert(self.lights, self.light)
	end

	-- swim: tail-lobe trail; glide: long wing-tip trails
	self:_trail(self:_anchor("TailFin", Vector3.new(0, 0.12, 0)), self:_anchor("TailFin", Vector3.new(0, -0.12, 0)), ColorSequence.new(PALE, COBALT), 0.3, 0.4)
	for _, side in { "L", "R" } do
		local bn = "Wing2." .. side
		self:_trail(self:_anchor(bn, Vector3.new(0, 0.06, 0)), self:_anchor(bn, Vector3.new(0, -0.06, 0)), ColorSequence.new(PALE, SKY), 0.7, 0.15, self.glideTrails)
	end

	-- bubbles: slow trickle from the gills, bursts from the mouth
	local bub = { Texture = TEX.glow, Color = ColorSequence.new(BUBBLE), LightEmission = 0.3, LightInfluence = 0.6,
		Size = ns(0.05 * s, 0.16 * s), Transparency = ns3(0.25, 0.35, 1), Lifetime = NumberRange.new(1.4, 2.4),
		Speed = NumberRange.new(0.4 * s, 1 * s), Acceleration = Vector3.new(0, 2 * s, 0), SpreadAngle = Vector2.new(25, 25),
		Drag = 0.6, EmissionDirection = Enum.NormalId.Top, Rate = 0.8 }
	self.trickle = self:_add("ParticleEmitter", self:_anchor("Head"), bub)
	bub.Rate = 0; bub.Speed = NumberRange.new(1 * s, 2.5 * s); bub.SpreadAngle = Vector2.new(70, 70)
	self.burst = self:_add("ParticleEmitter", mouth, bub)

	-- Glide pieces (Rate 0, fired by Signature)
	self.froth = self:_add("ParticleEmitter", tail, { Texture = TEX.smoke, Color = ColorSequence.new(Color3.fromRGB(230, 248, 255)), LightEmission = 0.3, LightInfluence = 0.6,
		Size = ns3(0.15 * s, 0.5 * s, 0.8 * s), Transparency = ns3(0.4, 0.65, 1), Lifetime = NumberRange.new(0.3, 0.55), Rate = 0,
		Speed = NumberRange.new(1.5 * s, 4 * s), SpreadAngle = Vector2.new(70, 70), Drag = 5, RotSpeed = NumberRange.new(-120, 120), Rotation = NumberRange.new(0, 360) })
	self.flash = self:_add("ParticleEmitter", body, { Texture = TEX.glow, Color = ColorSequence.new(PALE, SKY), LightEmission = 1, LightInfluence = 0,
		Size = ns3(0.5 * s, 3 * s, 1.5 * s), Transparency = ns3(0.4, 0.3, 1), Lifetime = NumberRange.new(0.3), Rate = 0, Speed = NumberRange.new(0), LockedToPart = true })
	self.ring = self:_add("ParticleEmitter", body, { Texture = TEX.ring, Color = ColorSequence.new(PALE, SKY), LightEmission = 1, LightInfluence = 0,
		Size = ns(0.4 * s, 5 * s), Transparency = ns(0.15, 1), Lifetime = NumberRange.new(0.35, 0.45), Rate = 0, Speed = NumberRange.new(0), ZOffset = 1,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, EmissionDirection = Enum.NormalId.Top })
	self.motes = self:_add("ParticleEmitter", body, { Texture = TEX.spark, Color = ColorSequence.new(PALE, SKY), LightEmission = 1, LightInfluence = 0,
		Size = ns3(0, 0.3 * s, 0), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.4, 0.9), Rate = 0,
		Speed = NumberRange.new(1 * s, 3 * s), SpreadAngle = Vector2.new(180, 180), Drag = 3 })

	self.boost, self.t = 0, 0
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 1.5)
		for _, l in self.lights do
			l.Brightness = 0.7 + 0.2 * math.sin(self.t * 2.6) + 3 * self.boost
			l.Range = (4 + 4 * self.boost) * s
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
	if self.trickle then self.trickle.Rate = on and 2 or 0.8 end
end

function VFX:Signature(speed)
	speed = speed or 1
	task.delay(SCULL / speed, function()
		if not self.alive then return end
		if self.froth then self.froth:Emit(12) end
		if self.burst then self.burst:Emit(6) end
	end)
	task.delay(SNAP / speed, function()
		if not self.alive then return end
		self.boost = 1
		if self.flash then self.flash:Emit(1) end
		if self.ring then self.ring:Emit(1) end
		if self.motes then self.motes.Rate = 14; self.motes:Emit(18) end
		for _, t in self.glideTrails do t.Enabled = true end
	end)
	task.delay(FOLD / speed, function()
		if not self.alive then return end
		if self.motes then self.motes.Rate = 0 end
		for _, t in self.glideTrails do t.Enabled = false end
	end)
	task.delay(LENGTH / speed, function()
		if self.alive and self.burst then self.burst:Emit(4) end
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
	table.clear(self.made); table.clear(self.trails); table.clear(self.glideTrails); table.clear(self.lights)
end

return VFX

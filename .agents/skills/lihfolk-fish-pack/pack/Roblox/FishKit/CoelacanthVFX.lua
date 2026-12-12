-- CoelacanthVFX (ModuleScript). local fx = VFX.attach(model, opts) ; fx:SetSwimming(true) ; fx:Signature() ; fx:Destroy()
-- Finds parts / Bones by name (exact or "<anything>_<Bone>"). MeshParts named Neon_* become Neon. Built-in particle textures only.
-- Works from a LocalScript on a model whose RootPart is anchored and moved by CFrame (all emitters live on the model's parts).
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX
local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.png",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	core = "rbxasset://textures/particles/explosion01_core_main.dds",
}
local TEAL, TEAL_WHITE, STEEL = Color3.fromRGB(57, 242, 212), Color3.fromRGB(200, 255, 245), Color3.fromRGB(120, 170, 215)
local PULSE_DELAY = 0.5 -- AncientPulse: first limb sweep (frame 15 of 30 fps)
local SWEEPS = { { "PecFan.L", 0.0 }, { "PecFan.R", 0.1 }, { "PelvicFan.L", 0.2 }, { "PelvicFan.R", 0.3 }, { "Dorsal2Fan", 0.43 }, { "AnalFan", 0.43 }, { "TailLobe", 0.55 } }

local function find(model, name)
	for _, d in model:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Bone")) and (d.Name == name or d.Name:sub(-#name - 1) == "_" .. name) then return d end
	end
end
local function anchor(self, name, offset)
	local host = find(self.model, name)
	if not host then return nil end
	local a = Instance.new("Attachment")
	a.Name = "VFX_" .. name
	a.Position = offset or Vector3.zero
	a.Parent = host
	table.insert(self.made, a)
	return a
end
local function emitter(self, parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in props do e[k] = v end
	e.Parent = parent
	table.insert(self.made, e)
	return e
end
local function ns(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local function fade(a, b, c) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) }) end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, runes = {}, sweepFx = {} }, VFX)
	-- rune meshes: Neon, each gets a glow emitter (flare on Signature) and the body ones share one light
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (d.Name:match("^Neon_") or d.Name:find("_Neon_")) then
			d.Material = Enum.Material.Neon
			local a = Instance.new("Attachment"); a.Name = "VFX_RuneGlow"; a.Parent = d; table.insert(self.made, a)
			table.insert(self.runes, emitter(self, a, { Texture = TEX.glow, Color = ColorSequence.new(TEAL_WHITE, TEAL), LightEmission = 1, LightInfluence = 0,
				Size = ns(1.2, 3.2), Transparency = fade(0.2, 0.45, 1), Lifetime = NumberRange.new(0.35, 0.55), Rate = 0, Speed = NumberRange.new(0),
				Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, LockedToPart = true, ZOffset = 1 }))
		end
	end
	local core = anchor(self, "Body1", Vector3.new(0, 0, 0))
	if core then
		self.light = Instance.new("PointLight")
		self.light.Color, self.light.Range, self.light.Brightness, self.light.Shadows = TEAL, 10, 0.6, false
		self.light.Parent = core
		table.insert(self.made, self.light)
		-- AncientPulse ripple: one flat ring (perpendicular to the attachment's up axis) + one camera-facing ring
		self.ringFlat = emitter(self, core, { Texture = TEX.ring, Color = ColorSequence.new(TEAL), LightEmission = 1, LightInfluence = 0,
			Size = ns(2, 18), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.9), Rate = 0, Speed = NumberRange.new(0.01), EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular, ZOffset = 1 })
		self.ringFace = emitter(self, core, { Texture = TEX.ring, Color = ColorSequence.new(TEAL_WHITE), LightEmission = 1, LightInfluence = 0,
			Size = ns(3, 14), Transparency = ns(0.2, 1), Lifetime = NumberRange.new(0.6), Rate = 0, Speed = NumberRange.new(0), ZOffset = 2 })
		self.motes = emitter(self, core, { Texture = TEX.spark, Color = ColorSequence.new(TEAL_WHITE, TEAL), LightEmission = 1, LightInfluence = 0,
			Size = fade(0, 0.35, 0), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.8, 1.4), Rate = 0, Speed = NumberRange.new(6, 11),
			SpreadAngle = Vector2.new(180, 180), Drag = 3 })
		-- ancient dust: slow teal motes drifting around the body
		self.dust = emitter(self, core, { Texture = TEX.spark, Color = ColorSequence.new(TEAL, STEEL), LightEmission = 0.8, LightInfluence = 0,
			Size = fade(0, 0.18, 0), Transparency = ns(0.3, 1), Lifetime = NumberRange.new(4, 6), Rate = 3, Speed = NumberRange.new(0.2, 0.6),
			SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			Acceleration = Vector3.new(0, 0.12, 0), Drag = 0.5 })
	end
	-- bubbles: slow trickle from the mouth + a burst on demand
	local mouth = anchor(self, "Jaw", Vector3.new(0, 0.3, -1.6))
	if mouth then
		local bub = { Texture = TEX.glow, Color = ColorSequence.new(Color3.fromRGB(200, 235, 255)), LightEmission = 0.3, LightInfluence = 0.6,
			Size = ns(0.12, 0.4), Transparency = fade(0.3, 0.35, 1), Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(1.2, 2.5),
			Acceleration = Vector3.new(0, 3, 0), SpreadAngle = Vector2.new(20, 20), RotSpeed = NumberRange.new(-30, 30), EmissionDirection = Enum.NormalId.Top }
		bub.Rate = 1.2
		self.bubbles = emitter(self, mouth, bub)
		bub.Rate = 0; bub.Speed = NumberRange.new(3, 6); bub.SpreadAngle = Vector2.new(50, 50)
		self.bubbleBurst = emitter(self, mouth, bub)
	end
	-- fin trails (limb fans + tail) and a small sweep flash per fin
	for _, spec in { { "PecFan.L", 0.5, 0.35 }, { "PecFan.R", 0.5, 0.35 }, { "PelvicFan.L", 0.4, 0.3 }, { "PelvicFan.R", 0.4, 0.3 }, { "TailFin", 1.6, 0.45 }, { "TailLobe", 0.5, 0.4 } } do
		local host = find(model, spec[1])
		if host then
			local a0 = anchor(self, spec[1], Vector3.new(0, spec[2], 0))
			local a1 = anchor(self, spec[1], Vector3.new(0, -spec[2], 0))
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = a0, a1
			t.Color = ColorSequence.new(TEAL, STEEL)
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
			t.LightEmission, t.Lifetime, t.MinLength, t.FaceCamera, t.Enabled = 0.7, spec[3], 0.1, true, false
			t.Parent = a0
			table.insert(self.made, t); table.insert(self.trails, t)
		end
	end
	for _, sw in SWEEPS do
		local a = anchor(self, sw[1])
		if a then
			self.sweepFx[sw[1]] = emitter(self, a, { Texture = TEX.spark, Color = ColorSequence.new(TEAL_WHITE, TEAL), LightEmission = 1, LightInfluence = 0,
				Size = ns(0.45, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.3, 0.6), Rate = 0, Speed = NumberRange.new(3, 7),
				SpreadAngle = Vector2.new(60, 60), Drag = 4 })
		end
	end
	self.boost, self.t = 0, 0
	self.conn = RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 1.6)
		if self.light then
			self.light.Brightness = 0.55 + 0.3 * math.sin(self.t * 1.7) + 4 * self.boost
			self.light.Range = 9 + 2 * math.sin(self.t * 1.7) + 8 * self.boost
		end
	end)
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
	if self.bubbles then self.bubbles.Rate = on and 2.5 or 1.2 end
end

-- AncientPulse: runes flare, each fin flashes as it sweeps, ripple rings + teal motes + bubble burst
function VFX:Signature(delay)
	delay = delay or PULSE_DELAY
	task.spawn(function()
		task.wait(delay)
		if not self.conn then return end
		self.boost = 1
		for _, e in self.runes do e:Emit(2) end
		if self.ringFace then self.ringFace:Emit(1) end
		if self.motes then self.motes:Emit(26) end
		if self.bubbleBurst then self.bubbleBurst:Emit(12) end
		local t0 = 0
		for _, sw in SWEEPS do
			task.wait(sw[2] - t0); t0 = sw[2]
			if not self.conn then return end
			local e = self.sweepFx[sw[1]]
			if e then e:Emit(8) end
		end
		if self.ringFlat then self.ringFlat:Emit(1) end
		task.wait(0.15)
		if self.ringFlat and self.conn then self.ringFlat:Emit(1); self.boost = 0.8; for _, e in self.runes do e:Emit(1) end end
	end)
end

function VFX:Destroy()
	if self.conn then self.conn:Disconnect(); self.conn = nil end
	for i = #self.made, 1, -1 do local o = self.made[i]; if o and o.Parent then o:Destroy() end end
	table.clear(self.made); table.clear(self.trails); table.clear(self.runes)
end

return VFX

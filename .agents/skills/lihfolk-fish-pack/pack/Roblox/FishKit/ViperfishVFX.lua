-- ViperfishVFX (ModuleScript). local fx = VFX.attach(model, opts) ; fx:SetSwimming(true) ; fx:Signature() ; fx:Destroy()
-- Finds parts by name (exact or "<anything>_<Bone>"). MeshParts named Neon_* become Neon. Built-in particle textures only.
-- Works from a LocalScript on a model whose RootPart is anchored and moved by CFrame (everything lives on the model's parts).
-- Offsets are measured at attach time from the rest pose (front = TailFin -> Head), so it does not depend on importer axes.
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX
local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.png",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	core = "rbxasset://textures/particles/explosion01_core_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}
local BLUE, ICE, VIOLET, INK = Color3.fromRGB(61, 139, 255), Color3.fromRGB(200, 230, 255), Color3.fromRGB(110, 80, 200), Color3.fromRGB(18, 12, 34)
local WIND, STRIKE = 8 / 30, 20 / 30 -- FangStrike: lure flare at the coil, jaw fully open at frame 20

local function find(model, name)
	local bone
	for _, d in model:GetDescendants() do
		if d.Name == name or d.Name:sub(-#name - 1) == "_" .. name then
			if d:IsA("BasePart") then return d end
			if d:IsA("Bone") then bone = bone or d end
		end
	end
	if bone and bone.Parent and bone.Parent:IsA("BasePart") then return bone.Parent, bone end
end
local function ns(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local function fade(a, b, c) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) }) end

-- attachment on a part, placed at a WORLD offset from the part (or bone) centre
local function anchor(self, name, worldOffset)
	local host, bone = find(self.model, name)
	if not host then return nil end
	local centre = bone and bone.WorldPosition or host.Position
	local a = Instance.new("Attachment")
	a.Name = "VFX_" .. name
	a.Position = host.CFrame:PointToObjectSpace(centre + (worldOffset or Vector3.zero))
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

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, photos = {}, restore = {} }, VFX)
	local head, tail = find(model, "Head"), find(model, "TailFin")
	local fwd = (head and tail) and (head.Position - tail.Position).Unit or model:GetPivot().LookVector
	local up = model:GetPivot().UpVector
	local len = (head and tail) and (head.Position - tail.Position).Magnitude or 4
	self.fwd, self.up = fwd, up

	-- Neon parts: photophores (blue glow, flash on Signature) + lure
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.restore[d] = d.Material
			d.Material = Enum.Material.Neon
			if d.Name:find("Photophores") then
				local a = Instance.new("Attachment"); a.Name = "VFX_PhotoGlow"; a.Parent = d; table.insert(self.made, a)
				table.insert(self.photos, { e = emitter(self, a, { Texture = TEX.glow, Color = ColorSequence.new(ICE, BLUE), LightEmission = 1, LightInfluence = 0,
					Size = ns(0.6, 1.6), Transparency = fade(0.35, 0.55, 1), Lifetime = NumberRange.new(0.3, 0.45), Rate = 0, Speed = NumberRange.new(0),
					Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, LockedToPart = true, ZOffset = 1 }),
					k = (d.Position - (head and head.Position or d.Position)):Dot(-fwd) })
			end
		end
	end
	table.sort(self.photos, function(a, b) return a.k < b.k end) -- front to back, for the ripple
	local belly = anchor(self, "Body2", -up * 0.2)
	if belly then
		self.bodyLight = Instance.new("PointLight")
		self.bodyLight.Color, self.bodyLight.Range, self.bodyLight.Brightness, self.bodyLight.Shadows = BLUE, 5, 0.4, false
		self.bodyLight.Parent = belly; table.insert(self.made, self.bodyLight)
	end
	-- lure: light, soft halo, drifting sparkle motes
	local lure = anchor(self, "Neon_Lure")
	if lure then
		self.lureLight = Instance.new("PointLight")
		self.lureLight.Color, self.lureLight.Range, self.lureLight.Brightness, self.lureLight.Shadows = BLUE, 7, 1.2, false
		self.lureLight.Parent = lure; table.insert(self.made, self.lureLight)
		self.halo = emitter(self, lure, { Texture = TEX.glow, Color = ColorSequence.new(ICE, BLUE), LightEmission = 1, LightInfluence = 0,
			Size = fade(0.5, 0.9, 0.5), Transparency = fade(0.5, 0.35, 1), Lifetime = NumberRange.new(0.8, 1.1), Rate = 3, Speed = NumberRange.new(0),
			LockedToPart = true, ZOffset = 1 })
		self.motes = emitter(self, lure, { Texture = TEX.spark, Color = ColorSequence.new(ICE, BLUE), LightEmission = 1, LightInfluence = 0,
			Size = fade(0, 0.12, 0), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(1.2, 2), Rate = 2, Speed = NumberRange.new(0.15, 0.4),
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -0.15, 0), Drag = 1 })
	end
	-- jaw tip: bubbles (trickle + burst), bite FX, fang trail
	local jaw = find(model, "Jaw")
	local jawReach = jaw and math.max(jaw.Size.X, jaw.Size.Y, jaw.Size.Z) * 0.45 or 0.6
	local mouth = anchor(self, "Jaw", fwd * jawReach + up * 0.2)
	if mouth then
		local bub = { Texture = TEX.glow, Color = ColorSequence.new(Color3.fromRGB(200, 230, 255)), LightEmission = 0.3, LightInfluence = 0.6,
			Size = ns(0.06, 0.2), Transparency = fade(0.3, 0.35, 1), Lifetime = NumberRange.new(1.8, 3), Speed = NumberRange.new(0.6, 1.3),
			Acceleration = Vector3.new(0, 1.6, 0), SpreadAngle = Vector2.new(20, 20), RotSpeed = NumberRange.new(-30, 30), EmissionDirection = Enum.NormalId.Top }
		bub.Rate = 1
		self.bubbles = emitter(self, mouth, bub)
		bub.Rate = 0; bub.Speed = NumberRange.new(1.5, 3.5); bub.SpreadAngle = Vector2.new(60, 60)
		self.bubbleBurst = emitter(self, mouth, bub)
		self.ring = emitter(self, mouth, { Texture = TEX.ring, Color = ColorSequence.new(ICE, BLUE), LightEmission = 1, LightInfluence = 0,
			Size = ns(0.8, 6.5), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.45), Rate = 0, Speed = NumberRange.new(0), ZOffset = 2 })
		self.flash = emitter(self, mouth, { Texture = TEX.core, Color = ColorSequence.new(ICE, BLUE), LightEmission = 1, LightInfluence = 0,
			Size = ns(1.6, 3), Transparency = ns(0.2, 1), Lifetime = NumberRange.new(0.18), Rate = 0, Speed = NumberRange.new(0), ZOffset = 3 })
		self.sparks = emitter(self, mouth, { Texture = TEX.spark, Color = ColorSequence.new(ICE, BLUE), LightEmission = 1, LightInfluence = 0,
			Size = ns(0.25, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.25, 0.5), Rate = 0, Speed = NumberRange.new(5, 10),
			SpreadAngle = Vector2.new(70, 70), Drag = 6 })
		self.ink = emitter(self, mouth, { Texture = TEX.smoke, Color = ColorSequence.new(VIOLET, INK), LightEmission = 0, LightInfluence = 0.3,
			Size = ns(0.5, 2.2), Transparency = fade(0.35, 0.6, 1), Lifetime = NumberRange.new(0.7, 1.1), Rate = 0, Speed = NumberRange.new(0.6, 1.6),
			SpreadAngle = Vector2.new(180, 180), Drag = 2, RotSpeed = NumberRange.new(-60, 60) })
		local a0 = anchor(self, "Jaw", fwd * jawReach + up * 0.6)
		local a1 = anchor(self, "Jaw", fwd * jawReach * 0.6 - up * 0.1)
		if a0 and a1 then
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = a0, a1
			t.Color, t.LightEmission, t.Lifetime, t.MinLength, t.FaceCamera, t.Enabled = ColorSequence.new(ICE, BLUE), 1, 0.22, 0.05, true, false
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			t.Parent = a0; table.insert(self.made, t); self.fangTrail = t
		end
	end
	-- tail + lure trails while swimming
	local tf = find(model, "TailFin")
	if tf then
		local h = math.max(tf.Size.X, tf.Size.Y, tf.Size.Z) * 0.4
		local a0, a1 = anchor(self, "TailFin", up * h - fwd * h * 0.4), anchor(self, "TailFin", -up * h - fwd * h * 0.4)
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = ColorSequence.new(BLUE, VIOLET)
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		t.LightEmission, t.Lifetime, t.MinLength, t.FaceCamera, t.Enabled = 0.8, 0.35, 0.05, true, false
		t.Parent = a0; table.insert(self.made, t); table.insert(self.trails, t)
	end
	if lure then
		local b = anchor(self, "Neon_Lure", -fwd * 0.05)
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = lure, b
		t.Color, t.LightEmission, t.Lifetime, t.WidthScale, t.FaceCamera, t.Enabled = ColorSequence.new(ICE, BLUE), 1, 0.3, NumberSequence.new(1, 0), true, false
		t.Transparency = ns(0.3, 1)
		t.Parent = lure; table.insert(self.made, t); table.insert(self.trails, t)
	end

	self.boost, self.t, self.nextRipple = 0, 0, 1.5
	self.conn = RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 1.8)
		if self.lureLight then
			self.lureLight.Brightness = 1 + 0.45 * math.sin(self.t * 2.3) + 5 * self.boost
			self.lureLight.Range = 6.5 + 1 * math.sin(self.t * 2.3) + 6 * self.boost
		end
		if self.bodyLight then self.bodyLight.Brightness = 0.35 + 2.5 * self.boost end
		-- idle ripple: photophores flash front -> back every few seconds
		if self.t >= self.nextRipple and #self.photos > 0 then
			self.nextRipple = self.t + 3.2
			task.spawn(function()
				for _, p in self.photos do
					if not self.conn then return end
					p.e:Emit(1); task.wait(0.06)
				end
			end)
		end
	end)
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
	if self.bubbles then self.bubbles.Rate = on and 2 or 1 end
end

-- FangStrike: lure flares on the coil, then at full gape a bite flash + shockwave ring, sparks, violet ink, bubbles, photophores blaze
function VFX:Signature(delay)
	task.spawn(function()
		task.wait(delay or 0)
		task.wait(WIND)
		if not self.conn then return end
		self.boost = 0.6
		if self.halo then self.halo:Emit(4) end
		if self.motes then self.motes:Emit(10) end
		if self.fangTrail then self.fangTrail.Enabled = true end
		task.wait(STRIKE - WIND)
		if not self.conn then return end
		self.boost = 1
		if self.flash then self.flash:Emit(1) end
		if self.ring then self.ring:Emit(1) end
		if self.sparks then self.sparks:Emit(28) end
		if self.ink then self.ink:Emit(10) end
		if self.bubbleBurst then self.bubbleBurst:Emit(14) end
		for _, p in self.photos do p.e:Emit(2) end
		task.wait(0.2) -- jaw slams shut
		if not self.conn then return end
		if self.ring then self.ring:Emit(1) end
		if self.sparks then self.sparks:Emit(10) end
		task.wait(0.2)
		if self.fangTrail then self.fangTrail.Enabled = false end
	end)
end

function VFX:Destroy()
	if self.conn then self.conn:Disconnect(); self.conn = nil end
	for part, m in self.restore do if part.Parent then part.Material = m end end
	for i = #self.made, 1, -1 do local o = self.made[i]; if o and o.Parent then o:Destroy() end end
	table.clear(self.made); table.clear(self.trails); table.clear(self.photos); table.clear(self.restore)
end

return VFX

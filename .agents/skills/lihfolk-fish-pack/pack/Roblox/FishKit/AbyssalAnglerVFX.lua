-- AbyssalAnglerVFX (ModuleScript). local fx = VFX.attach(model) ; fx:SetSwimming(true) ; fx:Signature() ; fx:Destroy()
-- Finds parts / Bones by name (exact or "<anything>_<Bone>", e.g. Neon_LureBulb). MeshParts named Neon_* become Neon. Built-in particle textures only.
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX
local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.png",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	core = "rbxasset://textures/particles/explosion01_core_main.dds",
}
local CYAN, CYAN_WHITE, TEAL = Color3.fromRGB(94, 242, 255), Color3.fromRGB(205, 252, 255), Color3.fromRGB(31, 200, 178)
local FLASH_DELAY = 0.6 -- LureFlash snap (frame 18 of 30 fps)

local function find(model, name)
	for _, d in model:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Bone")) and (d.Name == name or d.Name:sub(-#name - 1) == "_" .. name) then return d end
	end
end
local function anchor(self, name, offset)
	local host = find(self.model, name)
	if not host then return nil end
	if host:IsA("Attachment") then return host end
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

function VFX.attach(model)
	local self = setmetatable({ model = model, made = {}, trails = {} }, VFX)
	local lure = anchor(self, "LureBulb")
	local mouth = anchor(self, "Jaw", Vector3.new(0, 1.2, -2))
	local body = find(model, "Body1")
	-- glow meshes (Neon_LureBulb, Neon_Eyes, Neon_Spots_*) render as Neon
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (d.Name:match("^Neon_") or d.Name:find("_Neon_")) then d.Material = Enum.Material.Neon end
	end

	-- lure: pulsing light + soft glow halo
	if lure then
		self.light = Instance.new("PointLight")
		self.light.Color, self.light.Range, self.light.Brightness, self.light.Shadows = CYAN_WHITE, 16, 2, false
		self.light.Parent = lure
		table.insert(self.made, self.light)
		self.halo = emitter(self, lure, { Texture = TEX.glow, Color = ColorSequence.new(CYAN_WHITE), LightEmission = 1, LightInfluence = 0,
			Size = ns(2.2, 3), Transparency = fade(0.55, 0.4, 1), Lifetime = NumberRange.new(0.5), Rate = 6, Speed = NumberRange.new(0),
			LockedToPart = true, ZOffset = 1 })
		self.flash = emitter(self, lure, { Texture = TEX.core, Color = ColorSequence.new(CYAN_WHITE), LightEmission = 1, LightInfluence = 0,
			Size = ns(3, 9), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.3), Rate = 0, Speed = NumberRange.new(0), ZOffset = 2 })
		self.ring = emitter(self, lure, { Texture = TEX.ring, Color = ColorSequence.new(CYAN), LightEmission = 1, LightInfluence = 0,
			Size = ns(1, 14), Transparency = ns(0.1, 1), Lifetime = NumberRange.new(0.55), Rate = 0, Speed = NumberRange.new(0), ZOffset = 2,
			Orientation = Enum.ParticleOrientation.FacingCamera })
		self.sparks = emitter(self, lure, { Texture = TEX.spark, Color = ColorSequence.new(CYAN), LightEmission = 1, LightInfluence = 0,
			Size = ns(0.5, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.4, 0.8), Rate = 0, Speed = NumberRange.new(10, 18),
			SpreadAngle = Vector2.new(180, 180), Drag = 4 })
	end

	-- bubbles: slow trickle from the mouth, burst on demand
	if mouth then
		local bub = { Texture = TEX.glow, Color = ColorSequence.new(Color3.fromRGB(190, 240, 255)), LightEmission = 0.3, LightInfluence = 0.6,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.45) }), Transparency = fade(0.3, 0.35, 1),
			Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(1.5, 3), Acceleration = Vector3.new(0, 3, 0), SpreadAngle = Vector2.new(20, 20),
			RotSpeed = NumberRange.new(-30, 30), EmissionDirection = Enum.NormalId.Top }
		bub.Rate = 1.5
		self.bubbles = emitter(self, mouth, bub)
		bub.Rate = 0; bub.Speed = NumberRange.new(3, 6); bub.SpreadAngle = Vector2.new(45, 45)
		self.bubbleBurst = emitter(self, mouth, bub)
	end

	-- drifting plankton motes around the body
	if body and body:IsA("BasePart") then
		self.plankton = emitter(self, body, { Texture = TEX.spark, Color = ColorSequence.new(CYAN, TEAL), LightEmission = 1, LightInfluence = 0,
			Size = fade(0, 0.25, 0), Transparency = ns(0.2, 1), Lifetime = NumberRange.new(4, 7), Rate = 5, Speed = NumberRange.new(0.2, 0.8),
			SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, Acceleration = Vector3.new(0, 0.15, 0), Drag = 0.5 })
	end

	-- fin / tail trails (two attachments per fin)
	for _, spec in { { "TailFin", Vector3.new(0, 2.6, 0), Vector3.new(0, -2.6, 0), 0.5 }, { "PecFin.L", Vector3.new(0, 1, 0), Vector3.new(0, -1, 0), 0.3 }, { "PecFin.R", Vector3.new(0, 1, 0), Vector3.new(0, -1, 0), 0.3 } } do
		local a0, a1 = anchor(self, spec[1], spec[2]), anchor(self, spec[1], spec[3])
		if a0 and a1 then
			if a0 == a1 then -- a Bone host: make a second attachment beside it
				a1 = Instance.new("Attachment"); a1.Position = spec[3] - spec[2]; a1.Parent = a0; table.insert(self.made, a1)
			end
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = a0, a1
			t.Color = ColorSequence.new(TEAL, CYAN)
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
			t.LightEmission, t.Lifetime, t.MinLength, t.FaceCamera, t.Enabled = 0.8, spec[4], 0.1, true, false
			t.Parent = a0
			table.insert(self.made, t); table.insert(self.trails, t)
		end
	end

	-- lure pulse: slow breathing glow, spikes after Signature()
	self.boost, self.t = 0, 0
	self.conn = RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 3)
		if self.light then self.light.Brightness = 1.6 + 1.1 * math.sin(self.t * 2.6) + 10 * self.boost end
		if self.light then self.light.Range = 14 + 3 * math.sin(self.t * 2.6) + 10 * self.boost end
	end)
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
	if self.bubbles then self.bubbles.Rate = on and 3 or 1.5 end
end

-- LureFlash: dim during the wind-up, then flash + ring burst + sparks + bubble burst at the snap
function VFX:Signature(delay)
	delay = delay or FLASH_DELAY
	task.spawn(function()
		if self.light then self.boost = 0 end
		task.wait(delay)
		if not self.conn then return end
		self.boost = 1
		if self.flash then self.flash:Emit(1) end
		if self.ring then self.ring:Emit(1); task.delay(0.08, function() if self.ring.Parent then self.ring:Emit(1) end end) end
		if self.sparks then self.sparks:Emit(24) end
		if self.bubbleBurst then self.bubbleBurst:Emit(14) end
	end)
end

function VFX:Destroy()
	if self.conn then self.conn:Disconnect(); self.conn = nil end
	for i = #self.made, 1, -1 do local o = self.made[i]; if o and o.Parent then o:Destroy() end end
	table.clear(self.made); table.clear(self.trails)
end

return VFX

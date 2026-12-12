-- GreatWhiteVFX (ModuleScript)
-- local fx = require(GreatWhiteVFX).attach(sharkModel)   -- call with the shark in its rest orientation
-- fx:SetSwimming(true|false|nil)  -- nil = automatic from how fast the model moves
-- fx:Signature()                   -- Bite: bubble burst, dark-red water cloud, shockwave rings, light flash, speed burst
-- fx:Destroy()
-- Finds parts / bones by the rig names (Head, Jaw, Body1, Dorsal, Pec.L, Pec.R, TailFin); mesh parts may be named "GreatWhite_<bone>".
-- Built-in textures only.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TEX = {
	bubble = "rbxasset://textures/particles/forcefield_glow_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	shock = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	line = "rbxasset://textures/particles/SquareParticle.png",
}
local WATER = Color3.fromRGB(190, 236, 255)
local BLOOD = Color3.fromRGB(96, 8, 16)

local VFX = {}
VFX.__index = VFX

local function findPart(model, key)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == key or d.Name:sub(-#key - 1) == "_" .. key) then
			return d
		end
	end
	return nil
end

-- attachment on the face of `part` that points most along the world direction `dir`
local function extreme(part, dir, inset, name)
	local d = part.CFrame:VectorToObjectSpace(dir)
	local a, s = math.abs(d.X), part.Size
	local v = Vector3.new(math.sign(d.X) * s.X / 2, 0, 0)
	if math.abs(d.Y) > a then a = math.abs(d.Y); v = Vector3.new(0, math.sign(d.Y) * s.Y / 2, 0) end
	if math.abs(d.Z) > a then v = Vector3.new(0, 0, math.sign(d.Z) * s.Z / 2) end
	local att = Instance.new("Attachment")
	att.Name = name
	att.Position = v * (inset or 1)
	att.Parent = part
	return att
end

local function normalTowards(part, dir)
	local d = part.CFrame:VectorToObjectSpace(dir)
	local ax = { { math.abs(d.X), d.X > 0 and Enum.NormalId.Right or Enum.NormalId.Left },
		{ math.abs(d.Y), d.Y > 0 and Enum.NormalId.Top or Enum.NormalId.Bottom },
		{ math.abs(d.Z), d.Z > 0 and Enum.NormalId.Back or Enum.NormalId.Front } }
	table.sort(ax, function(p, q) return p[1] > q[1] end)
	return ax[1][2]
end

local function seq(...)
	local t, a = {}, { ... }
	for i = 1, #a, 2 do table.insert(t, NumberSequenceKeypoint.new(a[i], a[i + 1])) end
	return NumberSequence.new(t)
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end

local function bubbles(parent, rate, size)
	return emitter(parent, {
		Name = "Bubbles", Texture = TEX.bubble, Color = ColorSequence.new(WATER), LightEmission = 0.4,
		Size = seq(0, size * 0.6, 0.3, size, 1, size * 0.8), Transparency = seq(0, 0.2, 0.7, 0.35, 1, 1),
		Lifetime = NumberRange.new(1.4, 2.6), Rate = rate, Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, 5, 0), Drag = 1.2,
		RotSpeed = NumberRange.new(-40, 40),
	})
end

function VFX.attach(model)
	local self = setmetatable({ model = model, made = {}, conns = {}, swimming = nil }, VFX)
	local function keep(x) table.insert(self.made, x); return x end
	local pivot = model:GetPivot()
	local fwd, up, right = pivot.LookVector, pivot.UpVector, pivot.RightVector

	local head = findPart(model, "Head")
	local body = findPart(model, "Body1") or head
	local dorsal = findPart(model, "Dorsal")
	local tail = findPart(model, "TailFin")
	assert(head and body, "GreatWhiteVFX: no Head / Body1 part found")

	-- mouth + gill points
	self.mouth = keep(extreme(head, fwd - up * 0.6, 0.8, "VFX_Mouth"))
	local gillL = keep(extreme(body, -right, 0.95, "VFX_GillL"))
	local gillR = keep(extreme(body, right, 0.95, "VFX_GillR"))

	-- slow bubble trickle (always), from the gills and the mouth corners
	self.trickle = {
		keep(bubbles(gillL, 1.5, 0.35)), keep(bubbles(gillR, 1.5, 0.35)), keep(bubbles(self.mouth, 1, 0.3)),
	}

	-- swim wake: bubble streams + trails off the dorsal, the pectoral tips and the tail
	self.wake, self.trails = {}, {}
	local function trail(a0, a1, width)
		local t = keep(Instance.new("Trail"))
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = ColorSequence.new(WATER)
		t.Transparency = seq(0, 0.45, 1, 1)
		t.WidthScale = seq(0, 1, 1, 0.15)
		t.Lifetime = 0.45
		t.MinLength = 0.05
		t.LightEmission = 0.5
		t.FaceCamera = false
		t.Enabled = false
		t.Parent = a0.Parent
		table.insert(self.trails, t)
	end
	if dorsal then
		local tip = keep(extreme(dorsal, up, 1, "VFX_DorsalTip"))
		local base = keep(extreme(dorsal, up, 0.15, "VFX_DorsalMid"))
		trail(base, tip)
		table.insert(self.wake, keep(bubbles(tip, 0, 0.28)))
	end
	for _, s in { { "Pec.L", -1 }, { "Pec.R", 1 } } do
		local p = findPart(model, s[1])
		if p then
			local tip = keep(extreme(p, right * s[2] - up * 0.5, 1, "VFX_PecTip"))
			local mid = keep(extreme(p, right * s[2] - up * 0.5, 0.2, "VFX_PecMid"))
			trail(mid, tip)
			table.insert(self.wake, keep(bubbles(tip, 0, 0.24)))
		end
	end
	if tail then
		trail(keep(extreme(tail, up, 1, "VFX_TailTop")), keep(extreme(tail, -up, 1, "VFX_TailLow")))
	end
	for _, e in self.wake do
		e.Acceleration = Vector3.new(0, 3, 0)
		e.Lifetime = NumberRange.new(0.8, 1.5)
	end

	-- speed lines: thin streaks shed backwards along the body
	self.speed = keep(emitter(body, {
		Name = "SpeedLines", Texture = TEX.line, Color = ColorSequence.new(Color3.new(1, 1, 1)), LightEmission = 1,
		Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = seq(0, -3, 1, -3),
		Size = seq(0, 0.08, 0.5, 0.12, 1, 0.04), Transparency = seq(0, 1, 0.15, 0.35, 1, 1),
		Lifetime = NumberRange.new(0.25, 0.45), Rate = 0, Speed = NumberRange.new(26, 40),
		SpreadAngle = Vector2.new(4, 4), EmissionDirection = normalTowards(body, -fwd),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}))

	-- bite pieces (emit only)
	self.burst = keep(bubbles(self.mouth, 0, 0.5))
	self.burst.Speed = NumberRange.new(6, 14)
	self.burst.SpreadAngle = Vector2.new(70, 70)
	self.blood = keep(emitter(self.mouth, {
		Name = "BloodCloud", Texture = TEX.smoke, Color = ColorSequence.new(BLOOD, Color3.fromRGB(46, 4, 10)),
		Size = seq(0, 1.5, 0.4, 5, 1, 8), Transparency = seq(0, 0.25, 0.6, 0.55, 1, 1),
		Lifetime = NumberRange.new(1.2, 2.2), Rate = 0, Speed = NumberRange.new(3, 8), SpreadAngle = Vector2.new(180, 180),
		Drag = 3, RotSpeed = NumberRange.new(-30, 30), Rotation = NumberRange.new(0, 360),
	}))
	self.shock = keep(emitter(self.mouth, {
		Name = "Shockwave", Texture = TEX.shock, Color = ColorSequence.new(WATER), LightEmission = 0.8,
		Size = seq(0, 1, 1, 16), Transparency = seq(0, 0.1, 1, 1), Lifetime = NumberRange.new(0.45),
		Rate = 0, Speed = NumberRange.new(0), LockedToPart = true,
	}))
	self.flash = keep(Instance.new("PointLight"))
	self.flash.Color, self.flash.Range, self.flash.Brightness = WATER, 22, 0
	self.flash.Parent = self.mouth

	-- swim state from movement speed (or the manual override)
	local last = pivot.Position
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		local pos = model:GetPivot().Position
		local v = (pos - last).Magnitude / math.max(dt, 1 / 240)
		last = pos
		local k = if self.swimming == nil then math.clamp((v - 2) / 14, 0, 1) else (self.swimming and 1 or 0)
		for _, e in self.wake do e.Rate = 16 * k end
		self.speed.Rate = 9 * k
		for _, t in self.trails do t.Enabled = k > 0.1 end
	end))
	return self
end

function VFX:SetSwimming(on)
	self.swimming = on
end

function VFX:Signature()
	self.burst:Emit(45)
	self.blood:Emit(16)
	self.shock:Emit(1)
	self.speed:Emit(14)
	task.delay(0.09, function()
		if self.shock.Parent then self.shock:Emit(1) end
	end)
	self.flash.Brightness = 3
	TweenService:Create(self.flash, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end

function VFX:Destroy()
	for _, c in self.conns do c:Disconnect() end
	for i = #self.made, 1, -1 do
		if self.made[i].Parent then self.made[i]:Destroy() end
	end
	table.clear(self.made)
end

return VFX

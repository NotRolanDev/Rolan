-- GoldenArowanaVFX (ModuleScript). Client-side look for the Golden Arowana.
--   local fx = require(GoldenArowanaVFX).attach(model, opts)   -- opts optional: { glow = false } keeps Neon_* as gold SmoothPlastic
--   fx:SetSwimming(true/false)  -- tail / fin / barbel trails + gold glint trickle
--   fx:Signature(delay?)        -- Leap: call when the Leap clip starts; at the jaw SNAP (0.62 s) gold flash, coin shower, sparkles, ring, bubbles
--   fx:Destroy()
-- Finds the rig's Bones (skinned GLB import) by name, falls back to a part "<Bone>" / "GoldenArowana_<Bone>".
-- Everything lives on Bones / parts of the model, so it works on an anchored RootPart moved by CFrame. Built-in textures only.
local TweenService = game:GetService("TweenService")

local TEX = {
	bubble = "rbxasset://textures/particles/forcefield_glow_main.dds",
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	flash = "rbxasset://textures/particles/explosion01_core_main.dds",
	coin = "rbxasset://textures/particles/fire_sparks_main.dds",
}
local GOLD = Color3.fromRGB(255, 196, 60)
local GOLD_HOT = Color3.fromRGB(255, 236, 150)
local RED = Color3.fromRGB(216, 50, 42)
local WATER = Color3.fromRGB(190, 232, 255)
local SNAP = 0.62 -- jaw snaps shut at frame ~19 of the 30 fps Leap clip

local VFX = {}
VFX.__index = VFX

local function find(model, name)
	local alt, part = "GoldenArowana_" .. name, nil
	for _, d in model:GetDescendants() do
		if d.Name == name or d.Name == alt then
			if d:IsA("Bone") or d:IsA("Attachment") then return d end
			if d:IsA("BasePart") and not part then part = d end
		end
	end
	return part
end
local function anchor(self, name, fallback)
	local inst = find(self.model, name) or (fallback and find(self.model, fallback))
	if not inst then return nil end
	if inst:IsA("Attachment") then return inst end
	local a = Instance.new("Attachment")
	a.Name = "AroFX_" .. name
	a.Parent = inst
	table.insert(self.made, a)
	return a
end
local function nk(t, v) return NumberSequenceKeypoint.new(t, v) end
local function seq(...) return NumberSequence.new({ ... }) end
local function emitter(self, parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in props do e[k] = v end
	e.Parent = parent
	table.insert(self.made, e)
	return e
end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, glints = {}, neon = {}, swimming = false }, VFX)
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			table.insert(self.neon, { part = d, mat = d.Material })
			d.Material = (opts.glow == false) and Enum.Material.SmoothPlastic or Enum.Material.Neon
		end
	end
	local mouth = anchor(self, "Mouth", "Jaw")
	local core = anchor(self, "Core", "Body2")

	-- bubbles: slow trickle + a small rising burst now
	if mouth then
		local bub = { Name = "AroBubbles", Texture = TEX.bubble, Color = ColorSequence.new(WATER),
			Size = seq(nk(0, .12), nk(.5, .22), nk(1, .3)), Transparency = seq(nk(0, .35), nk(.8, .5), nk(1, 1)),
			Lifetime = NumberRange.new(1.6, 2.6), Rate = 1.2, Speed = NumberRange.new(.6, 1.4), SpreadAngle = Vector2.new(25, 25),
			Acceleration = Vector3.new(0, 4, 0), Drag = 1.5, LightEmission = .35, ZOffset = .2 }
		self.bubbles = emitter(self, mouth, bub)
		bub.Name, bub.Rate, bub.Speed, bub.SpreadAngle = "AroBubbleBurst", 0, NumberRange.new(2, 4), Vector2.new(60, 60)
		self.bubbleBurst = emitter(self, mouth, bub)
		self.bubbleBurst:Emit(8)
		-- jaw-snap pieces: hot flash, gold coin shower (falls), four-point sparkles
		self.flash = emitter(self, mouth, { Name = "AroFlash", Texture = TEX.flash, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, 1.5), nk(.3, 6), nk(1, 8)), Transparency = seq(nk(0, .1), nk(1, 1)),
			Lifetime = NumberRange.new(.35), Rate = 0, Speed = NumberRange.new(0), LightEmission = 1, ZOffset = 1 })
		self.coins = emitter(self, mouth, { Name = "AroCoins", Texture = TEX.coin, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, .32), nk(.7, .28), nk(1, 0)), Transparency = seq(nk(0, 0), nk(.8, .1), nk(1, 1)),
			Lifetime = NumberRange.new(1.2, 1.9), Rate = 0, Speed = NumberRange.new(5, 11), SpreadAngle = Vector2.new(70, 70),
			EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, -14, 0), Drag = 1.2,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-400, 400), LightEmission = .8, LockedToPart = false })
		self.sparks = emitter(self, mouth, { Name = "AroSparkles", Texture = TEX.sparkle, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, .7), nk(.4, .45), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)),
			Lifetime = NumberRange.new(.5, 1.0), Rate = 0, Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(180, 180),
			Drag = 4, Rotation = NumberRange.new(0, 360), LightEmission = 1, LockedToPart = false })
		self.ring = emitter(self, mouth, { Name = "AroRing", Texture = TEX.ring, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, 1), nk(1, 9)), Transparency = seq(nk(0, .1), nk(1, 1)), Lifetime = NumberRange.new(.5),
			Rate = 0, Speed = NumberRange.new(0), LightEmission = 1, ZOffset = 1.5 })
	end

	-- trails while swimming: tail fan, long dorsal/anal sails, pectorals, barbels
	local function trail(a0, a1, life, c0, c1)
		a0, a1 = anchor(self, a0), anchor(self, a1)
		if not (a0 and a1) then return end
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Lifetime, t.MinLength = life, .05
		t.Color = ColorSequence.new(c0, c1)
		t.Transparency = seq(nk(0, .4), nk(1, 1))
		t.WidthScale = seq(nk(0, 1), nk(1, .2))
		t.LightEmission, t.FaceCamera, t.Enabled = .6, true, false
		t.Parent = a0
		table.insert(self.made, t); table.insert(self.trails, t)
	end
	trail("Tail2", "TailTip", .45, GOLD_HOT, RED)
	trail("Dorsal2", "DorsalTip", .35, GOLD, RED)
	trail("Anal2", "AnalTip", .35, GOLD, RED)
	trail("PecL2", "PecTipL", .25, GOLD_HOT, GOLD)
	trail("PecR2", "PecTipR", .25, GOLD_HOT, GOLD)
	trail("BarbelL2", "BarbelTipL", .3, GOLD_HOT, RED)
	trail("BarbelR2", "BarbelTipR", .3, GOLD_HOT, RED)

	-- gold glints flicking off the scale armour + warm body light
	if core then
		table.insert(self.glints, emitter(self, core, { Name = "AroGlints", Texture = TEX.sparkle, Color = ColorSequence.new(GOLD_HOT),
			Size = seq(nk(0, 0), nk(.3, .35), nk(1, 0)), Transparency = seq(nk(0, .1), nk(1, 1)),
			Lifetime = NumberRange.new(.4, .8), Rate = 3, Speed = NumberRange.new(0), Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Rotation = NumberRange.new(0, 360), LightEmission = 1 }))
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = GOLD, .5, 9, false
		light.Parent = core
		table.insert(self.made, light)
		self.light = light
	end
	local tail = anchor(self, "TailTip", "Tail2")
	if tail then
		table.insert(self.glints, emitter(self, tail, { Name = "AroTailDust", Texture = TEX.sparkle, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, .35), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)), Lifetime = NumberRange.new(.5, .9),
			Rate = 2, Speed = NumberRange.new(.2, .8), SpreadAngle = Vector2.new(180, 180), Drag = 3, LightEmission = 1, LockedToPart = false }))
	end
	return self
end

function VFX:SetSwimming(on)
	self.swimming = on
	for _, t in self.trails do t.Enabled = on end
	for _, e in self.glints do e.Rate = on and 8 or 2.5 end
	if self.bubbles then self.bubbles.Rate = on and 2.4 or 1.2 end
end

-- Leap: anticipation dip, then at the jaw SNAP a gold flash, coin shower, sparkles, ring and bubbles.
function VFX:Signature(delay)
	local alive = self.made
	for _, t in self.trails do t.Enabled = true end
	task.delay(delay or SNAP, function()
		if self.made ~= alive or #alive == 0 then return end
		if self.flash then self.flash:Emit(2) end
		if self.ring then self.ring:Emit(1) end
		if self.coins then self.coins:Emit(28) end
		if self.sparks then self.sparks:Emit(22) end
		if self.bubbleBurst then self.bubbleBurst:Emit(10) end
		for _, e in self.glints do e:Emit(10) end
		local light = self.light
		if light then
			light.Brightness, light.Range = 6, 20
			TweenService:Create(light, TweenInfo.new(.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = .5, Range = 9 }):Play()
		end
	end)
	task.delay(2.1, function()
		if not self.swimming then for _, t in self.trails do t.Enabled = false end end
	end)
end

function VFX:Destroy()
	for _, n in self.neon do if n.part.Parent then n.part.Material = n.mat end end
	for _, i in self.made do i:Destroy() end
	self.made = {}
	table.clear(self.trails); table.clear(self.glints)
end

return VFX

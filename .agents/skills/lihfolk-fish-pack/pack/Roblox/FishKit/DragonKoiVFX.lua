-- DragonKoiVFX (ModuleScript). Client-side look for the Dragon Koi.
--   local fx = require(DragonKoiVFX).attach(model, { glow = true })   -- opts optional
--   opts.glow: MeshParts named Neon_* (gold crown / gill rims / tail ring) become Material Neon; default = gold SmoothPlastic
--   fx:SetSwimming(true/false)  -- fin / tail / whisker trails + sparkle trail rate
--   fx:Bubbles(n)               -- extra bubble burst from the mouth
--   fx:Signature()              -- Ascend: golden flash, ripple rings, sparkle + petal burst
--   fx:Destroy()
-- Finds the rig's Bones (skinned GLB import) by name; falls back to a part named "<Bone>" or "DragonKoi_<Bone>".
-- Built-in textures only.

local TweenService = game:GetService("TweenService")

local TEX = {
	bubble = "rbxasset://textures/particles/forcefield_glow_main.dds",
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	flash = "rbxasset://textures/particles/explosion01_core_main.dds",
	petal = "rbxasset://textures/particles/SquareParticle.png",
}

local GOLD = Color3.fromRGB(242, 193, 78)
local GOLD_HOT = Color3.fromRGB(255, 232, 150)
local VERMILION = Color3.fromRGB(232, 67, 42)
local PALE = Color3.fromRGB(251, 236, 192)
local PETAL_A = Color3.fromRGB(255, 183, 201)
local PETAL_B = Color3.fromRGB(255, 143, 177)
local WATER = Color3.fromRGB(170, 230, 255)

local VFX = {}
VFX.__index = VFX

local function find(model: Instance, name: string): Instance?
	local alt = "DragonKoi_" .. name
	local part: Instance? = nil
	for _, d in model:GetDescendants() do
		if d.Name == name or d.Name == alt then
			if d:IsA("Bone") or d:IsA("Attachment") then return d end
			if d:IsA("BasePart") and not part then part = d end
		end
	end
	return part
end

-- an Attachment-like anchor (Bone, Attachment, or a new Attachment in the part)
local function anchor(self, name: string, fallback: string?): Attachment?
	local inst = find(self.model, name) or (fallback and find(self.model, fallback))
	if not inst then return nil end
	if inst:IsA("Attachment") then return inst :: Attachment end
	local a = Instance.new("Attachment")
	a.Name = "KoiFX_" .. name
	a.Parent = inst
	table.insert(self.made, a)
	return a
end

local function seq(...) return NumberSequence.new({ ... }) end
local function nk(t, v) return NumberSequenceKeypoint.new(t, v) end

local function emitter(self, parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do (e :: any)[k] = v end
	e.Parent = parent
	table.insert(self.made, e)
	return e
end

function VFX.attach(model: Model, opts: { glow: boolean? }?)
	local self = setmetatable({ model = model, made = {}, trails = {}, sparkles = {}, swimming = false, neon = {} }, VFX)
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (string.sub(d.Name, 1, 5) == "Neon_" or string.find(d.Name, "_Neon_", 1, true)) then
			table.insert(self.neon, { part = d, mat = d.Material })
			d.Material = (opts and opts.glow) and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end
	local core = anchor(self, "Core", "Body2")
	local mouth = anchor(self, "Mouth", "Head")

	-- bubbles: slow trickle + a small rising burst now
	if mouth then
		self.bubbles = emitter(self, mouth, {
			Name = "KoiBubbles", Texture = TEX.bubble, Color = ColorSequence.new(WATER),
			Size = seq(nk(0, .18), nk(.5, .32), nk(1, .4)), Transparency = seq(nk(0, .35), nk(.8, .5), nk(1, 1)),
			Lifetime = NumberRange.new(1.6, 2.6), Rate = 1.4, Speed = NumberRange.new(.6, 1.6), SpreadAngle = Vector2.new(25, 25),
			Acceleration = Vector3.new(0, 5, 0), Drag = 1.5, LightEmission = .35, ZOffset = .2,
		})
		self.bubbles:Emit(10)
	end

	-- fin / tail / whisker trails (on while swimming)
	local function trail(a0name: string, a1name: string, life: number, c0: Color3, c1: Color3)
		local a0, a1 = anchor(self, a0name), anchor(self, a1name)
		if not (a0 and a1) then return end
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Lifetime, t.MinLength = life, .05
		t.Color = ColorSequence.new(c0, c1)
		t.Transparency = seq(nk(0, .35), nk(1, 1))
		t.WidthScale = seq(nk(0, 1), nk(1, .2))
		t.LightEmission, t.FaceCamera, t.Enabled = .55, true, false
		t.Parent = a0
		table.insert(self.made, t); table.insert(self.trails, t)
	end
	trail("TailU2", "TailUTip", .45, GOLD_HOT, VERMILION)
	trail("TailD2", "TailDTip", .45, GOLD_HOT, VERMILION)
	trail("PecL2", "PecTipL", .3, PALE, VERMILION)
	trail("PecR2", "PecTipR", .3, PALE, VERMILION)
	trail("WhiskL3", "WhiskTipL", .35, GOLD, VERMILION)
	trail("WhiskR3", "WhiskTipR", .35, GOLD, VERMILION)

	-- gold sparkle trail from both tail lobes
	for _, n in { "TailUTip", "TailDTip" } do
		local a = anchor(self, n, n == "TailUTip" and "TailU3" or "TailD3")
		if a then
			table.insert(self.sparkles, emitter(self, a, {
				Name = "KoiSparkleTrail", Texture = TEX.sparkle, Color = ColorSequence.new(GOLD_HOT, GOLD),
				Size = seq(nk(0, .45), nk(.3, .3), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)),
				Lifetime = NumberRange.new(.6, 1.1), Rate = 4, Speed = NumberRange.new(.2, .8), SpreadAngle = Vector2.new(180, 180),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90), Drag = 3, LightEmission = 1,
				LockedToPart = false,
			}))
		end
	end

	if core then
		-- ripple rings: flat expanding shockwave rings (trickle)
		self.rings = emitter(self, core, {
			Name = "KoiRipples", Texture = TEX.ring, Color = ColorSequence.new(WATER),
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular, EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(.01), Size = seq(nk(0, 1.5), nk(1, 11)), Transparency = seq(nk(0, .55), nk(1, 1)),
			Lifetime = NumberRange.new(1.4, 1.8), Rate = .35, LightEmission = .6, LockedToPart = false,
		})
		-- cherry-petal motes drifting around the fish
		self.petals = emitter(self, core, {
			Name = "KoiPetals", Texture = TEX.petal, Color = ColorSequence.new(PETAL_A, PETAL_B),
			Size = seq(nk(0, .16), nk(.5, .26), nk(1, 0)), Transparency = seq(nk(0, .2), nk(.85, .3), nk(1, 1)),
			Lifetime = NumberRange.new(2.5, 4), Rate = 3, Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, -.4, 0), Drag = 1.2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-160, 160),
			LightEmission = .25, LockedToPart = false,
		})
		-- warm koi glow + the flash source
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = GOLD, .5, 10, false
		light.Parent = core
		table.insert(self.made, light)
		self.light = light
		self.flash = emitter(self, core, {
			Name = "KoiFlash", Texture = TEX.flash, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, 4), nk(.3, 14), nk(1, 18)), Transparency = seq(nk(0, .1), nk(1, 1)),
			Lifetime = NumberRange.new(.45), Rate = 0, Speed = NumberRange.new(0), LightEmission = 1, ZOffset = 1,
		})
		self.burst = emitter(self, core, {
			Name = "KoiBurst", Texture = TEX.sparkle, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, .7), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)),
			Lifetime = NumberRange.new(.6, 1.2), Rate = 0, Speed = NumberRange.new(10, 22), SpreadAngle = Vector2.new(180, 180),
			Drag = 4, Rotation = NumberRange.new(0, 360), LightEmission = 1, LockedToPart = false,
		})
	end
	return self
end

function VFX:SetSwimming(on: boolean)
	self.swimming = on
	for _, t in self.trails do t.Enabled = on end
	for _, e in self.sparkles do e.Rate = on and 14 or 4 end
	if self.bubbles then self.bubbles.Rate = on and 2.5 or 1.4 end
end

function VFX:Bubbles(n: number?)
	if self.bubbles then self.bubbles:Emit(n or 8) end
end

-- Ascend: call at the clip's surge (~0.55 s in). Golden flash + rings + sparkle and petal burst.
function VFX:Signature()
	if self.flash then self.flash:Emit(2) end
	if self.burst then self.burst:Emit(40) end
	if self.rings then self.rings:Emit(3) end
	if self.petals then self.petals:Emit(18) end
	for _, e in self.sparkles do e:Emit(16) end
	self:Bubbles(14)
	for _, t in self.trails do t.Enabled = true end
	local light = self.light :: PointLight?
	if light then
		light.Brightness, light.Range = 7, 22
		TweenService:Create(light, TweenInfo.new(.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = .5, Range = 10 }):Play()
	end
	task.delay(1.6, function()
		if not self.swimming then for _, t in self.trails do t.Enabled = false end end
	end)
end

function VFX:Destroy()
	for _, n in self.neon do if n.part.Parent then n.part.Material = n.mat end end
	for _, i in self.made do i:Destroy() end
	table.clear(self.made); table.clear(self.trails); table.clear(self.sparkles)
end

return VFX

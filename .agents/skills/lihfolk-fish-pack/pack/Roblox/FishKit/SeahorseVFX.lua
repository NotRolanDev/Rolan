-- SeahorseVFX (ModuleScript). Client-side look for the Crowned Seahorse.
--   local fx = require(SeahorseVFX).attach(model, opts)
--   fx:SetSwimming(true/false)  -- dorsal / tail trails on, faster bubble + coronet sparkle rate
--   fx:Signature()              -- TailCurl: call when the clip starts; coronet flash + spin swirl + gold sparkle ribbon
--   fx:Destroy()
-- opts (optional): { glow = false } keeps Neon_* parts SmoothPlastic (default: Neon).
-- Finds Bones (skinned GLB import) by name, also "<Model>_<Bone>" / "Seahorse_<Bone>"; a BasePart host gets an Attachment.
-- Works from a LocalScript on a model whose RootPart is anchored and moved by CFrame (all emitters live on attachments/bones).
-- Built-in rbxasset://textures/particles/* textures only.

local TweenService = game:GetService("TweenService")

local TEX = {
	bubble = "rbxasset://textures/particles/forcefield_glow_main.dds",
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	flash = "rbxasset://textures/particles/explosion01_core_main.dds",
}

local AQUA = Color3.fromRGB(62, 240, 222)
local AQUA_HOT = Color3.fromRGB(198, 255, 248)
local GOLD = Color3.fromRGB(247, 200, 68)
local GOLD_HOT = Color3.fromRGB(255, 236, 160)
local CORAL = Color3.fromRGB(255, 106, 77)
local WATER = Color3.fromRGB(170, 230, 255)

-- TailCurl clip timing (s): coil tight, spin window
local COIL, SPIN_END = 0.62, 1.42

local VFX = {}
VFX.__index = VFX

local function find(model: Instance, name: string): Instance?
	local alts = { name, model.Name .. "_" .. name, "Seahorse_" .. name }
	local part: Instance? = nil
	for _, d in model:GetDescendants() do
		for _, n in alts do
			if d.Name == n then
				if d:IsA("Bone") or d:IsA("Attachment") then return d end
				if d:IsA("BasePart") and not part then part = d end
			end
		end
	end
	return part
end

local function seq(...) return NumberSequence.new({ ... }) end
local function nk(t, v) return NumberSequenceKeypoint.new(t, v) end

function VFX:_anchor(name: string, fallback: string?): Attachment?
	local inst = find(self.model, name) or (fallback and find(self.model, fallback))
	if not inst then return nil end
	if inst:IsA("Attachment") then return inst :: Attachment end
	local a = Instance.new("Attachment")
	a.Name = "SeahorseFX_" .. name
	a.Parent = inst
	table.insert(self.made, a)
	return a
end

function VFX:_emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do (e :: any)[k] = v end
	e.Parent = parent
	table.insert(self.made, e)
	return e
end

function VFX:_trail(a0name: string, a1name: string, life: number, c0: Color3, c1: Color3, w: number?): Trail?
	local a0, a1 = self:_anchor(a0name), self:_anchor(a1name)
	if not (a0 and a1) then return nil end
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a0, a1
	t.Lifetime, t.MinLength = life, .02
	t.Color = ColorSequence.new(c0, c1)
	t.Transparency = seq(nk(0, .3), nk(1, 1))
	t.WidthScale = seq(nk(0, w or 1), nk(1, .1))
	t.LightEmission, t.FaceCamera, t.Enabled = .7, true, false
	t.Parent = a0
	table.insert(self.made, t)
	table.insert(self.trails, t)
	return t
end

function VFX.attach(model: Model, opts: { glow: boolean? }?)
	local self = setmetatable({ model = model, made = {}, trails = {}, neon = {}, swimming = false, alive = true }, VFX)
	local glow = not (opts and opts.glow == false)
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (string.sub(d.Name, 1, 5) == "Neon_" or string.find(d.Name, "_Neon_", 1, true)) then
			table.insert(self.neon, { part = d, mat = d.Material })
			d.Material = glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end

	local mouth = self:_anchor("Mouth", "Jaw")
	local crown = self:_anchor("CoronetTip", "Head")
	local core = self:_anchor("Body2", "Root")
	local tip = self:_anchor("TailTip", "Tail5")

	-- bubbles from the snout: slow trickle + a small burst now
	if mouth then
		self.bubbles = self:_emitter(mouth, {
			Name = "SeahorseBubbles", Texture = TEX.bubble, Color = ColorSequence.new(WATER),
			Size = seq(nk(0, .08), nk(.5, .15), nk(1, .2)), Transparency = seq(nk(0, .3), nk(.8, .5), nk(1, 1)),
			Lifetime = NumberRange.new(1.4, 2.4), Rate = 1.2, Speed = NumberRange.new(.3, .8), SpreadAngle = Vector2.new(20, 20),
			Acceleration = Vector3.new(0, 2.5, 0), Drag = 1.5, LightEmission = .35, ZOffset = .1, LockedToPart = false,
		})
		self.bubbles:Emit(8)
	end

	-- coronet: soft aqua glow, drifting star sparkles, a flash source
	if crown then
		self.crownSparkle = self:_emitter(crown, {
			Name = "CoronetSparkles", Texture = TEX.sparkle, Color = ColorSequence.new(AQUA_HOT, AQUA),
			Size = seq(nk(0, .25), nk(.4, .18), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)),
			Lifetime = NumberRange.new(.6, 1.1), Rate = 3, Speed = NumberRange.new(.2, .7), SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120), Drag = 2, LightEmission = 1, LockedToPart = false,
		})
		self.crownFlash = self:_emitter(crown, {
			Name = "CoronetFlash", Texture = TEX.flash, Color = ColorSequence.new(AQUA_HOT, AQUA),
			Size = seq(nk(0, .8), nk(.3, 3), nk(1, 4)), Transparency = seq(nk(0, .1), nk(1, 1)),
			Lifetime = NumberRange.new(.4), Rate = 0, Speed = NumberRange.new(0), LightEmission = 1, ZOffset = .5,
		})
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = AQUA, .6, 6, false
		light.Parent = crown
		table.insert(self.made, light)
		self.light = light
	end

	-- swim trails: dorsal fin edge and the curling tail tip
	self:_trail("Dorsal1", "DorsalTip", .3, GOLD_HOT, CORAL, .6)
	self:_trail("Tail5", "TailTip", .35, GOLD_HOT, CORAL, .5)

	-- signature pieces: spin swirl rings around the trunk, gold ribbon sparkles off the tail tip
	if core then
		self.swirl = self:_emitter(core, {
			Name = "SpinSwirl", Texture = TEX.ring, Color = ColorSequence.new(AQUA_HOT, WATER),
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular, EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(.01), Size = seq(nk(0, 1), nk(1, 5)), Transparency = seq(nk(0, .35), nk(1, 1)),
			Lifetime = NumberRange.new(.7, .9), Rate = 0, LightEmission = .8, LockedToPart = false,
		})
	end
	if tip then
		self.ribbon = self:_emitter(tip, {
			Name = "TailRibbon", Texture = TEX.sparkle, Color = ColorSequence.new(GOLD_HOT, GOLD),
			Size = seq(nk(0, .3), nk(.4, .2), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)),
			Lifetime = NumberRange.new(.5, .9), Rate = 0, Speed = NumberRange.new(.1, .5), SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360), Drag = 3, LightEmission = 1, LockedToPart = false,
		})
	end
	return self
end

function VFX:SetSwimming(on: boolean)
	self.swimming = on
	for _, t in self.trails do t.Enabled = on end
	if self.bubbles then self.bubbles.Rate = on and 2 or 1.2 end
	if self.crownSparkle then self.crownSparkle.Rate = on and 5 or 3 end
end

-- TailCurl: call at clip start. Coronet flash at the coil, swirl rings + sparkle ribbon through the spin.
function VFX:Signature()
	if self.bubbles then self.bubbles:Emit(6) end
	for _, t in self.trails do t.Enabled = true end
	task.delay(COIL, function()
		if not self.alive then return end
		if self.crownFlash then self.crownFlash:Emit(2) end
		if self.crownSparkle then self.crownSparkle:Emit(18) end
		if self.swirl then self.swirl:Emit(3) end
		if self.ribbon then self.ribbon.Rate = 40 end
		local light = self.light :: PointLight?
		if light then
			light.Brightness, light.Range = 5, 12
			TweenService:Create(light, TweenInfo.new(SPIN_END - COIL + .3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = .6, Range = 6 }):Play()
		end
	end)
	task.delay((COIL + SPIN_END) / 2, function()
		if self.alive and self.swirl then self.swirl:Emit(2) end
	end)
	task.delay(SPIN_END, function()
		if not self.alive then return end
		if self.ribbon then self.ribbon.Rate = 0 end
		if self.bubbles then self.bubbles:Emit(10) end
		if not self.swimming then for _, t in self.trails do t.Enabled = false end end
	end)
end

function VFX:Destroy()
	self.alive = false
	for _, n in self.neon do if n.part.Parent then n.part.Material = n.mat end end
	for _, i in self.made do i:Destroy() end
	table.clear(self.made); table.clear(self.trails)
end

return VFX

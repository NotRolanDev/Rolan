-- BettaFishVFX (ModuleScript). Client-side look for the Betta Fish.
--   local fx = require(BettaFishVFX).attach(model, opts)
--   fx:SetSwimming(true/false)  -- veil trails off the fin tips on, faster bubbles + edge shimmer
--   fx:Signature()              -- Flare: call when the clip starts; gill pulse rings, fin-edge shimmer burst, iridescent glow swell
--   fx:Destroy()
-- opts (optional): { glow = false } keeps Neon_* parts (Neon_FinEdge_*) SmoothPlastic (default: Neon).
-- Finds Bones (skinned GLB import) by name, also "<Model>_<Bone>" / "BettaFish_<Bone>"; a BasePart host gets an Attachment.
-- Works from a LocalScript on a model whose RootPart is anchored and moved by CFrame (all emitters live on attachments/bones).
-- Built-in rbxasset://textures/particles/* textures only.

local TweenService = game:GetService("TweenService")

local TEX = {
	bubble = "rbxasset://textures/particles/forcefield_glow_main.dds",
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	flash = "rbxasset://textures/particles/explosion01_core_main.dds",
}

local CYAN = Color3.fromRGB(111, 244, 255)
local PINK = Color3.fromRGB(255, 122, 240)
local CRIMSON = Color3.fromRGB(212, 20, 58)
local VIOLET = Color3.fromRGB(116, 40, 200)
local WATER = Color3.fromRGB(170, 230, 255)

-- Flare clip timing (s): gills snap open, shimmer ends
local SNAP, SHIMMER_END = 0.5, 1.45

local VFX = {}
VFX.__index = VFX

local function find(model: Instance, name: string): Instance?
	local alts = { name, model.Name .. "_" .. name, "BettaFish_" .. name }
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
	a.Name = "BettaFX_" .. name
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

function VFX:_trail(a0name: string, a1name: string, life: number, c0: Color3, c1: Color3, w: number?)
	local a0, a1 = self:_anchor(a0name), self:_anchor(a1name)
	if not (a0 and a1) then return end
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a0, a1
	t.Lifetime, t.MinLength = life, .02
	t.Color = ColorSequence.new(c0, c1)
	t.Transparency = seq(nk(0, .4), nk(1, 1))
	t.WidthScale = seq(nk(0, w or 1), nk(1, .1))
	t.LightEmission, t.FaceCamera, t.Enabled = .8, true, false
	t.Parent = a0
	table.insert(self.made, t)
	table.insert(self.trails, t)
end

function VFX.attach(model: Model, opts: { glow: boolean? }?)
	local self = setmetatable({ model = model, made = {}, trails = {}, shimmers = {}, neon = {}, swimming = false, alive = true }, VFX)
	local glow = not (opts and opts.glow == false)
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (string.sub(d.Name, 1, 5) == "Neon_" or string.find(d.Name, "_Neon_", 1, true)) then
			table.insert(self.neon, { part = d, mat = d.Material })
			d.Material = glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end

	local mouth = self:_anchor("Mouth", "Head")
	local core = self:_anchor("Core", "Body1")

	-- bubbles: slow trickle + a small rising burst now
	if mouth then
		self.bubbles = self:_emitter(mouth, {
			Name = "BettaBubbles", Texture = TEX.bubble, Color = ColorSequence.new(WATER),
			Size = seq(nk(0, .07), nk(.5, .13), nk(1, .18)), Transparency = seq(nk(0, .3), nk(.8, .5), nk(1, 1)),
			Lifetime = NumberRange.new(1.4, 2.4), Rate = 1.2, Speed = NumberRange.new(.3, .8), SpreadAngle = Vector2.new(20, 20),
			Acceleration = Vector3.new(0, 2.5, 0), Drag = 1.5, LightEmission = .35, ZOffset = .1, LockedToPart = false,
		})
		self.bubbles:Emit(8)
		-- flare pulse rings off the face
		self.pulse = self:_emitter(mouth, {
			Name = "FlarePulse", Texture = TEX.ring, Color = ColorSequence.new(PINK, VIOLET),
			Size = seq(nk(0, .4), nk(1, 3.2)), Transparency = seq(nk(0, .25), nk(1, 1)),
			Lifetime = NumberRange.new(.5, .6), Rate = 0, Speed = NumberRange.new(.01), LightEmission = .9, LockedToPart = true,
		})
	end

	-- veil trails off the fin tips (swimming)
	self:_trail("CaudM3", "CaudTipM", .4, PINK, VIOLET, .7)
	self:_trail("CaudU3", "CaudTipU", .35, CYAN, VIOLET, .5)
	self:_trail("CaudD3", "CaudTipD", .35, CYAN, VIOLET, .5)
	self:_trail("DorsalB3", "DorsalTip", .3, CYAN, CRIMSON, .4)
	self:_trail("AnalB3", "AnalTip", .3, PINK, CRIMSON, .4)

	-- iridescent shimmer along the glowing fin edges
	for _, n in { "CaudTipU", "CaudTipM", "CaudTipD", "DorsalTip", "AnalTip" } do
		local a = self:_anchor(n)
		if a then
			table.insert(self.shimmers, self:_emitter(a, {
				Name = "EdgeShimmer", Texture = TEX.sparkle, Color = ColorSequence.new(CYAN, PINK),
				Size = seq(nk(0, .18), nk(.4, .12), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)),
				Lifetime = NumberRange.new(.4, .8), Rate = 1.5, Speed = NumberRange.new(.1, .5), SpreadAngle = Vector2.new(180, 180),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120), Drag = 3, LightEmission = 1, LockedToPart = false,
			}))
		end
	end

	-- soft violet glow + the flash source
	if core then
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = VIOLET, .4, 5, false
		light.Parent = core
		table.insert(self.made, light)
		self.light = light
		self.flash = self:_emitter(core, {
			Name = "FlareFlash", Texture = TEX.flash, Color = ColorSequence.new(PINK, VIOLET),
			Size = seq(nk(0, 1), nk(.3, 4), nk(1, 5)), Transparency = seq(nk(0, .3), nk(1, 1)),
			Lifetime = NumberRange.new(.4), Rate = 0, Speed = NumberRange.new(0), LightEmission = 1, ZOffset = -1,
		})
	end
	return self
end

function VFX:SetSwimming(on: boolean)
	self.swimming = on
	for _, t in self.trails do t.Enabled = on end
	if self.bubbles then self.bubbles.Rate = on and 2 or 1.2 end
	for _, e in self.shimmers do e.Rate = on and 4 or 1.5 end
end

-- Flare: call at clip start. At the snap: pulse rings, flash, glow swell; edge shimmer pours until the fins settle.
function VFX:Signature()
	for _, t in self.trails do t.Enabled = true end
	task.delay(SNAP, function()
		if not self.alive then return end
		if self.pulse then self.pulse:Emit(3) end
		if self.flash then self.flash:Emit(1) end
		for _, e in self.shimmers do e:Emit(10); e.Rate = 22 end
		local light = self.light :: PointLight?
		if light then
			light.Brightness, light.Range = 4, 10
			TweenService:Create(light, TweenInfo.new(SHIMMER_END - SNAP + .3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = .4, Range = 5 }):Play()
		end
	end)
	task.delay(SNAP + .35, function()
		if self.alive and self.pulse then self.pulse:Emit(2) end
	end)
	task.delay(SHIMMER_END, function()
		if not self.alive then return end
		for _, e in self.shimmers do e.Rate = self.swimming and 4 or 1.5 end
		if self.bubbles then self.bubbles:Emit(6) end
		if not self.swimming then for _, t in self.trails do t.Enabled = false end end
	end)
end

function VFX:Destroy()
	self.alive = false
	for _, n in self.neon do if n.part.Parent then n.part.Material = n.mat end end
	for _, i in self.made do i:Destroy() end
	table.clear(self.made); table.clear(self.trails); table.clear(self.shimmers)
end

return VFX

-- OceanSunfishVFX (ModuleScript). Client-side look for the Ocean Sunfish.
--   local fx = require(OceanSunfishVFX).attach(model, opts)   -- opts optional: { glow = false } keeps Neon_* as SmoothPlastic
--   fx:SetSwimming(true/false)  -- moonlight trails off the dorsal / anal tips + clavus, faster bubble trickle
--   fx:Signature(delay?)        -- Sunbathe: call when the Sunbathe clip starts; from the roll (0.85 s) shafts of sunlight
--                                  fall on the fish, its flank shimmers, rims pulse; all fades out by ~2.6 s
--   fx:Destroy()
-- Finds the rig's Bones (skinned GLB import) by name, falls back to a part "<Bone>" / "OceanSunfish_<Bone>".
-- Light-ray tops hang on the model's PrimaryPart (or first BasePart), so it all follows an anchored RootPart moved by CFrame.
-- Built-in textures / plain colours only.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TEX = {
	bubble = "rbxasset://textures/particles/forcefield_glow_main.dds",
	sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	glow = "rbxasset://textures/particles/forcefield_glow_main.png",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
}
local MOON = Color3.fromRGB(205, 232, 255)
local MOON_DEEP = Color3.fromRGB(120, 170, 235)
local SUN = Color3.fromRGB(255, 238, 190)
local WATER = Color3.fromRGB(190, 232, 255)
local ROLL, HOLD_END, LENGTH = 0.85, 2.3, 3.0
local RAYS = { { -3.5, -1.5 }, { -1.2, 1.0 }, { 1.0, -0.6 }, { 3.2, 1.4 }, { 0.2, 2.6 } } -- x / z offsets of the shafts (studs)

local VFX = {}
VFX.__index = VFX

local function find(model, name)
	local alt, part = "OceanSunfish_" .. name, nil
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
	a.Name = "SunFX_" .. name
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
	local self = setmetatable({ model = model, made = {}, trails = {}, neon = {}, rays = {}, swimming = false, sun = 0, t = 0 }, VFX)
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			table.insert(self.neon, { part = d, mat = d.Material, col = d.Color })
			d.Material = (opts.glow == false) and Enum.Material.SmoothPlastic or Enum.Material.Neon
		end
	end
	local mouth = anchor(self, "Mouth", "Jaw")
	local core = anchor(self, "Core", "Body2")

	-- bubbles: slow trickle from the little "o" mouth + a small rising burst now
	if mouth then
		local bub = { Name = "SunBubbles", Texture = TEX.bubble, Color = ColorSequence.new(WATER),
			Size = seq(nk(0, .15), nk(.5, .28), nk(1, .38)), Transparency = seq(nk(0, .35), nk(.8, .5), nk(1, 1)),
			Lifetime = NumberRange.new(2, 3.2), Rate = 0.9, Speed = NumberRange.new(.5, 1.2), SpreadAngle = Vector2.new(20, 20),
			Acceleration = Vector3.new(0, 3.5, 0), Drag = 1.2, LightEmission = .35, ZOffset = .2 }
		self.bubbles = emitter(self, mouth, bub)
		bub.Name, bub.Rate, bub.Speed, bub.SpreadAngle = "SunBubbleBurst", 0, NumberRange.new(2, 4), Vector2.new(60, 60)
		self.bubbleBurst = emitter(self, mouth, bub)
		self.bubbleBurst:Emit(8)
	end

	-- moonlight trails off the two tall blades and the clavus (on while swimming)
	local function trail(a0, a1, life, w)
		a0, a1 = anchor(self, a0), anchor(self, a1)
		if not (a0 and a1) then return end
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a0, a1
		t.Lifetime, t.MinLength = life, .05
		t.Color = ColorSequence.new(MOON, MOON_DEEP)
		t.Transparency = seq(nk(0, .35), nk(1, 1))
		t.WidthScale = seq(nk(0, w), nk(1, .15))
		t.LightEmission, t.FaceCamera, t.Enabled = .8, true, false
		t.Parent = a0
		table.insert(self.made, t); table.insert(self.trails, t)
	end
	trail("Dorsal2", "DorsalTip", .6, 1)
	trail("Anal2", "AnalTip", .6, 1)
	trail("Clavus", "ClavusTip", .4, .7)
	trail("PecL", "PecTipL", .3, .6)
	trail("PecR", "PecTipR", .3, .6)

	if core then
		-- soft moonlight glow around the body + the body light
		self.halo = emitter(self, core, { Name = "SunHalo", Texture = TEX.glow, Color = ColorSequence.new(MOON),
			Size = seq(nk(0, 9), nk(1, 10)), Transparency = seq(nk(0, 1), nk(.5, .88), nk(1, 1)), Lifetime = NumberRange.new(2),
			Rate = .8, Speed = NumberRange.new(0), LightEmission = 1, LightInfluence = 0, ZOffset = -2, LockedToPart = true })
		self.shimmer = emitter(self, core, { Name = "SunShimmer", Texture = TEX.sparkle, Color = ColorSequence.new(SUN, MOON),
			Size = seq(nk(0, 0), nk(.3, .5), nk(1, 0)), Transparency = seq(nk(0, 0), nk(1, 1)), Lifetime = NumberRange.new(.4, .9),
			Rate = 0, Speed = NumberRange.new(2.5, 5), SpreadAngle = Vector2.new(180, 180), Drag = 6,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), LightEmission = 1, LockedToPart = false })
		self.motes = emitter(self, core, { Name = "SunMotes", Texture = TEX.sparkle, Color = ColorSequence.new(SUN),
			Size = seq(nk(0, 0), nk(.4, .22), nk(1, 0)), Transparency = seq(nk(0, .2), nk(1, 1)), Lifetime = NumberRange.new(2, 3),
			Rate = 0, Speed = NumberRange.new(.3, 1), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -.4, 0),
			LightEmission = 1, LockedToPart = false })
		self.ring = emitter(self, core, { Name = "SunRing", Texture = TEX.ring, Color = ColorSequence.new(SUN),
			Size = seq(nk(0, 3), nk(1, 16)), Transparency = seq(nk(0, .3), nk(1, 1)), Lifetime = NumberRange.new(.8),
			Rate = 0, Speed = NumberRange.new(0), LightEmission = 1, ZOffset = 1 })
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = MOON, .4, 12, false
		light.Parent = core
		table.insert(self.made, light)
		self.light = light
		-- light shafts: plain-colour Beams from points above the fish down onto the body (hidden until Sunbathe)
		local host = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		if host then
			for i, o in RAYS do
				local top = Instance.new("Attachment")
				top.Name = "SunRayTop" .. i
				top.Parent = host
				top.WorldPosition = core.WorldPosition + Vector3.new(o[1] + 3, 12, o[2])
				table.insert(self.made, top)
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = top, core
				b.Color = ColorSequence.new(SUN)
				b.LightEmission, b.LightInfluence, b.FaceCamera = 1, 0, true
				b.Width0, b.Width1 = 2.6 + (i % 2), 1.2
				b.Segments, b.Enabled = 2, false
				b.Parent = top
				table.insert(self.made, b); table.insert(self.rays, b)
			end
		end
	end

	self.conn = RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		local k = self.sun
		for i, b in self.rays do
			b.Enabled = k > .01
			if b.Enabled then
				local a = .55 + .25 * math.sin(self.t * 2.2 + i * 1.7) -- shafts flicker like light through waves
				local tr = 1 - k * (1 - a)
				b.Transparency = seq(nk(0, 1), nk(.25, tr), nk(.8, tr + (1 - tr) * .4), nk(1, 1))
			end
		end
		if self.light then
			self.light.Brightness = .4 + .15 * math.sin(self.t * 1.3) + 3 * k
			self.light.Range = 12 + 8 * k
			self.light.Color = MOON:Lerp(SUN, k)
		end
	end)
	table.insert(self.made, self.conn)
	return self
end

function VFX:SetSwimming(on)
	self.swimming = on
	for _, t in self.trails do t.Enabled = on end
	if self.bubbles then self.bubbles.Rate = on and 1.8 or 0.9 end
end

-- Sunbathe: rolls onto its side (0.85 s), basks in shafts of sunlight with a shimmering flank, rolls back (~2.6 s).
function VFX:Signature(delay)
	local alive = self.made
	local t0 = delay or 0
	task.delay(t0 + ROLL, function()
		if self.made ~= alive or #alive == 0 then return end
		local v = Instance.new("NumberValue")
		v.Value = self.sun
		v.Changed:Connect(function(x) self.sun = x end)
		TweenService:Create(v, TweenInfo.new(.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 1 }):Play()
		if self.ring then self.ring:Emit(1) end
		if self.motes then self.motes:Emit(24) end
		if self.bubbleBurst then self.bubbleBurst:Emit(10) end
		if self.shimmer then self.shimmer.Rate = 26 end
		for _, t in self.trails do t.Enabled = true end
		task.wait(HOLD_END - ROLL)
		if self.made ~= alive then v:Destroy(); return end
		if self.shimmer then self.shimmer.Rate = 0 end
		local tw = TweenService:Create(v, TweenInfo.new(LENGTH - HOLD_END, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 0 })
		tw:Play(); tw.Completed:Wait(); v:Destroy()
		if not self.swimming then for _, t in self.trails do t.Enabled = false end end
	end)
end

function VFX:Destroy()
	for _, n in self.neon do if n.part.Parent then n.part.Material = n.mat end end
	for _, i in self.made do
		if typeof(i) == "RBXScriptConnection" then i:Disconnect() else i:Destroy() end
	end
	self.made = {}
	table.clear(self.trails); table.clear(self.rays)
end

return VFX

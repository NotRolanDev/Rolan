-- CosmicVoidWhaleVFX (ModuleScript). Built-in particle textures only.
-- local fx = require(CosmicVoidWhaleVFX).attach(model)   fx:Signature() (StarSong, 4.2 s)   fx:SetSwimming(bool)   fx:Destroy()
local RunService = game:GetService("RunService")
local V = Vector3.new
local TEX = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	vortex = "rbxasset://textures/particles/forcefield_vortex_main.dds",
	square = "rbxasset://textures/particles/SquareParticle.png",
}
local CY, PK, GD, WH = Color3.fromRGB(90, 238, 255), Color3.fromRGB(255, 90, 208), Color3.fromRGB(255, 229, 150), Color3.fromRGB(225, 244, 255)
-- model-space points (Roblox axes, studs) measured from the Blender build; BBOX = rest bounding-box centre
local P = {
	BBOX = V(-0.00, 10.12, 0.84), MOUTH = V(-0.00, -0.38, -48.35), BLOW = V(-0.00, 9.94, -29.46), HALO = V(-0.00, 20.95, -8.69), CORE = V(-0.00, 0.94, 0.00), BELLY = V(-0.00, -5.67, 3.78),
	WING_L = V(-35.11, -9.22, 0.95), WING_L_IN = V(-32.10, -8.61, -3.56), WING_R = V(35.11, -9.22, 0.95), WING_R_IN = V(32.10, -8.61, -3.56),
	FLUKE_L = V(-20.40, 0.94, 50.62), FLUKE_L_IN = V(-15.30, 0.94, 44.46), FLUKE_R = V(20.40, 0.94, 50.62), FLUKE_R_IN = V(15.30, 0.94, 44.46),
	EYE_L = V(-11.02, 2.22, -31.92), EYE_R = V(11.02, 2.22, -31.92),
}
local function seq(...) local t, a = {}, {...}
	for i = 1, #a, 2 do t[#t + 1] = NumberSequenceKeypoint.new(a[i], a[i + 1]) end
	return NumberSequence.new(t) end
local function cseq(...) local t, a = {}, {...}
	if #a == 1 then return ColorSequence.new(a[1]) end
	for i, c in a do t[#t + 1] = ColorSequenceKeypoint.new((i - 1) / (#a - 1), c) end
	return ColorSequence.new(t) end

local VFX = {}
VFX.__index = VFX

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ made = {}, conns = {}, trails = {}, restore = {}, model = model }, VFX)
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts[#parts + 1] = d
			if d:IsA("MeshPart") and string.sub(d.Name, 1, 5) == "Neon_" then   -- constellations, halo, wing edges, moon rim, eye
				self.restore[d] = d.Material; d.Material = Enum.Material.Neon
			end
		end
	end
	local function find(bone)            -- part "<bone>" or "<Model>_<bone>" (plain find: bone names contain dots)
		for _, p in parts do
			local n = p.Name
			if n == bone or n:sub(-#bone - 1) == "_" .. bone then return p end
		end
		return model.PrimaryPart or parts[1]
	end
	local box = model:GetBoundingBox()
	local origin = CFrame.new(box.Position) * model:GetPivot().Rotation * CFrame.new(-P.BBOX)
	local function att(bone, pos, name)
		local a = Instance.new("Attachment"); a.Name = name; a.Parent = find(bone)
		a.WorldCFrame = origin * CFrame.new(pos); table.insert(self.made, a); return a
	end
	local function emitter(parent, props)
		local e = Instance.new("ParticleEmitter")
		for k, v in props do e[k] = v end
		e.Parent = parent; table.insert(self.made, e); return e
	end
	local function field(bone, pos, size, name)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.Transparency = 1; p.CanCollide = false; p.CanQuery = false
		p.CanTouch = false; p.Massless = true; p.Anchored = false; p.CastShadow = false; p.CFrame = origin * CFrame.new(pos); p.Parent = model
		local w = Instance.new("WeldConstraint"); w.Part0 = find(bone); w.Part1 = p; w.Parent = p
		table.insert(self.made, p); return p
	end
	local function light(parent, col, range, b)
		local l = Instance.new("PointLight"); l.Color = col; l.Range = range; l.Brightness = b; l.Shadows = false; l.Parent = parent
		table.insert(self.made, l); return l
	end

	-- bubbles: slow trickle from the blowhole + a rising burst (Signature)
	local blow = att("Head", P.BLOW, "Blowhole")
	self.bubbles = emitter(blow, { Texture = TEX.ring, Rate = 1.5, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(14, 14), Acceleration = V(0, 2, 0), Drag = 0.4, EmissionDirection = Enum.NormalId.Top,
		Size = seq(0, 0.5, 0.5, 1.2, 1, 1.8), Transparency = seq(0, 0.35, 0.8, 0.55, 1, 1), Color = cseq(Color3.fromRGB(210, 235, 255)),
		LightEmission = 0.3, RotSpeed = NumberRange.new(-20, 20) })

	-- star dust: twinkling specks drifting around the whole body + soft cosmic light
	local dust = field("Body2", P.CORE, V(22, 16, 60), "StarDustField")
	self.dust = emitter(dust, { Texture = TEX.spark, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Rate = 26, Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(0, 0.6), Size = seq(0, 0, 0.3, 0.55, 1, 0),
		Transparency = seq(0, 1, 0.3, 0.1, 1, 1), Color = cseq(CY, WH, PK), LightEmission = 1, Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60) })
	self.coreLight = light(dust, Color3.fromRGB(150, 120, 255), 40, 0.8)

	-- halo: orbiting sparkles locked to the spinning ring + its glow
	local halo = att("Halo", P.HALO, "HaloCore")
	self.haloSpark = emitter(halo, { Texture = TEX.spark, Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Rate = 18, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(0, 0.3), LockedToPart = true,
		Size = seq(0, 0, 0.3, 0.7, 1, 0), Transparency = seq(0, 0.8, 0.3, 0, 1, 1), Color = cseq(GD, WH), LightEmission = 1 })
	self.haloSpark.ShapePartial = 0.15
	self.haloLight = light(halo, GD, 26, 1.2)
	for _, e in { { "Head", P.EYE_L }, { "Head", P.EYE_R } } do
		local a = att(e[1], e[2], "EyeGlow")
		emitter(a, { Texture = TEX.glow, Rate = 3, Lifetime = NumberRange.new(0.6, 0.9), Speed = NumberRange.new(0, 0), LockedToPart = true,
			Size = seq(0, 1.2, 0.5, 1.8, 1, 1.2), Transparency = seq(0, 0.6, 0.5, 0.35, 1, 1), Color = cseq(Color3.fromRGB(255, 204, 77)), LightEmission = 1 })
	end

	-- fin trails: nebula wing tips (pink / cyan) and the crescent fluke tips (white)
	local function trail(bone, a, b, c0, c1, w, life)
		local a0, a1 = att(bone, a, "TrailTip"), att(bone, b, "TrailRoot")
		local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = life; tr.MinLength = 0.1
		tr.Color = cseq(c0, c1); tr.Transparency = seq(0, 0.35, 1, 1); tr.WidthScale = seq(0, w, 1, 0.1)
		tr.LightEmission = 0.9; tr.FaceCamera = true; tr.Enabled = opts.Swimming ~= false; tr.Parent = a0
		table.insert(self.made, tr); table.insert(self.trails, tr); return tr
	end
	trail("Pec2.L", P.WING_L, P.WING_L_IN, PK, CY, 1, 0.9); trail("Pec2.R", P.WING_R, P.WING_R_IN, CY, PK, 1, 0.9)
	trail("TailFin", P.FLUKE_L, P.FLUKE_L_IN, WH, CY, 0.8, 0.7); trail("TailFin", P.FLUKE_R, P.FLUKE_R_IN, WH, CY, 0.8, 0.7)
	self.wingSpark = {}
	for _, w in { { "Pec2.L", P.WING_L }, { "Pec2.R", P.WING_R } } do
		local a = att(w[1], w[2], "WingSpark")
		table.insert(self.wingSpark, emitter(a, { Texture = TEX.spark, Rate = 4, Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(0, 1),
			Size = seq(0, 0.6, 1, 0), Transparency = seq(0, 0, 1, 1), Color = cseq(PK, GD, CY), LightEmission = 1, Drag = 2 }))
	end

	-- StarSong: song rings rolling out of the mouth, a star burst, rising halo rings, glowing throat
	local mouth = att("Jaw", P.MOUTH, "SongMouth")          -- attachment faces the model's front (-Z)
	self.rings = emitter(mouth, { Texture = TEX.ring, Rate = 0, Lifetime = NumberRange.new(1.4, 1.6), Speed = NumberRange.new(16, 18),
		EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, SpreadAngle = Vector2.new(0, 0),
		Size = seq(0, 3, 1, 26), Transparency = seq(0, 0.1, 0.7, 0.4, 1, 1), Color = cseq(CY, PK), LightEmission = 1, Drag = 0.8 })
	self.burst = emitter(mouth, { Texture = TEX.spark, Rate = 0, Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(12, 30),
		SpreadAngle = Vector2.new(70, 70), EmissionDirection = Enum.NormalId.Front, Drag = 2.5, Size = seq(0, 1.4, 0.6, 1, 1, 0),
		Transparency = seq(0, 0, 0.8, 0.2, 1, 1), Color = cseq(GD, WH, CY, PK), LightEmission = 1, RotSpeed = NumberRange.new(-180, 180) })
	self.mouthGlow = emitter(mouth, { Texture = TEX.glow, Rate = 0, Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(0, 0),
		LockedToPart = true, Size = seq(0, 5, 1, 9), Transparency = seq(0, 0.3, 1, 1), Color = cseq(CY), LightEmission = 1 })
	self.mouthLight = light(mouth, CY, 30, 0)
	self.haloRings = emitter(halo, { Texture = TEX.ring, Rate = 0, Lifetime = NumberRange.new(1.2, 1.4), Speed = NumberRange.new(10, 12),
		EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular, SpreadAngle = Vector2.new(0, 0),
		Size = seq(0, 10, 1, 30), Transparency = seq(0, 0.2, 1, 1), Color = cseq(GD, CY), LightEmission = 1 })
	self.haloLightBase = self.haloLight.Brightness

	local t0 = os.clock()
	table.insert(self.conns, RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		self.coreLight.Brightness = 0.6 + 0.3 * math.noise(t * 1.3, 0.2)
	end))
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
end

function VFX:Signature()   -- StarSong 4.2 s: dip 0-0.75, rise + jaw open 1.25, sings to ~2.9, settles by 3.6
	local token = {}; self.token = token
	local function at(t, fn) task.delay(t, function() if self.token == token and self.rings.Parent then fn() end end) end
	at(0.1, function() self.haloSpark.Rate = 4; self.haloLight.Brightness = 0.4; self.dust.Rate = 60 end)
	at(1.1, function()
		self.burst:Emit(90); self.haloRings:Emit(1); self.mouthLight.Brightness = 3; self.mouthGlow.Rate = 12
		self.haloSpark.Rate = 70; self.haloLight.Brightness = 3; self.bubbles:Emit(14)
		for _, w in self.wingSpark do w.Rate = 60 end
		for _, tr in self.trails do tr.Enabled = true; tr.WidthScale = NumberSequence.new(2, 0.2) end
	end)
	for i, t in { 1.25, 1.65, 2.05, 2.45, 2.85 } do
		at(t, function() self.rings:Emit(1); if i % 2 == 1 then self.haloRings:Emit(1) end; self.burst:Emit(12) end)
	end
	at(3.0, function() self.mouthGlow.Rate = 0; self.mouthLight.Brightness = 0.6; self.bubbles:Emit(10) end)
	at(3.6, function()
		self.mouthLight.Brightness = 0; self.haloSpark.Rate = 18; self.haloLight.Brightness = self.haloLightBase; self.dust.Rate = 26
		for _, w in self.wingSpark do w.Rate = 4 end
		for _, tr in self.trails do tr.WidthScale = NumberSequence.new(1, 0.1) end
	end)
end

function VFX:Destroy()
	self.token = nil
	for _, c in self.conns do c:Disconnect() end
	for i = #self.made, 1, -1 do local o = self.made[i]; if o.Parent then o:Destroy() end end
	for p, m in self.restore do if p.Parent then p.Material = m end end
	table.clear(self.made); table.clear(self.trails); table.clear(self.restore)
end

return VFX

-- WhaleSharkVFX (ModuleScript). Built-in particle textures only.
-- local fx = require(WhaleSharkVFX).attach(model)   fx:Signature()  (FilterFeed)   fx:SetSwimming(bool)   fx:Destroy()
local RunService = game:GetService("RunService")
local V = Vector3.new
local TEX = {
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	bubble = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	square = "rbxasset://textures/particles/SquareParticle.png",
}
-- model-space points (Roblox axes, studs) measured from the Blender build; BBOX = rest bounding-box centre
local P = {
	BBOX = V(-0.00, 2.65, 0.41), MOUTH = V(0.00, -0.60, -22.90), FIELD = V(0.00, -0.60, -25.20), GILL_L = V(-5.60, 0.30, -15.20), GILL_R = V(5.60, 0.30, -15.20), BACK = V(0.00, 4.60, -1.00), BLOW = V(0.00, 4.80, -11.00),
	TAIL_TOP = V(0.00, 9.40, 23.00), TAIL_TOP_IN = V(0.00, 5.00, 20.60), TAIL_BOT = V(0.00, -4.90, 20.50), TAIL_BOT_IN = V(0.00, -2.40, 18.80),
	PEC_L = V(-13.00, -3.70, -2.60), PEC_L_IN = V(-10.40, -3.00, -2.00), PEC_R = V(13.00, -3.70, -2.60), PEC_R_IN = V(10.40, -3.00, -2.00),
}
local function seq(...) local t, a = {}, {...}
	for i = 1, #a, 2 do t[#t + 1] = NumberSequenceKeypoint.new(a[i], a[i + 1]) end
	return NumberSequence.new(t) end
local function cseq(c0, c1) return ColorSequence.new(c0, c1 or c0) end

local VFX = {}
VFX.__index = VFX

function VFX.attach(model)
	local self = setmetatable({ made = {}, conns = {}, trails = {}, model = model }, VFX)
	local parts = {}
	for _, d in model:GetDescendants() do if d:IsA("BasePart") then parts[#parts + 1] = d end end
	local function find(bone)       -- part named "<bone>" or "...<_bone>" (no patterns: bone names contain dots)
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
		a.WorldPosition = origin:PointToWorldSpace(pos); table.insert(self.made, a); return a
	end
	local function emitter(parent, props)
		local e = Instance.new("ParticleEmitter")
		for k, v in props do e[k] = v end
		e.Parent = parent; table.insert(self.made, e); return e
	end
	local function field(bone, pos, size, name)     -- invisible welded box that gives emitters a shape
		local host = find(bone)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.Transparency = 1; p.CanCollide = false; p.CanQuery = false
		p.CanTouch = false; p.Massless = true; p.Anchored = false; p.CastShadow = false
		p.CFrame = origin * CFrame.new(pos); p.Parent = model
		local w = Instance.new("WeldConstraint"); w.Part0 = host; w.Part1 = p; w.Parent = p
		table.insert(self.made, p); return p
	end

	-- bubbles: slow trickle from the gills + a big slow stream off the back
	self.bubbles = {}
	for _, g in { { "Head", P.GILL_L }, { "Head", P.GILL_R } } do
		local a = att(g[1], g[2], "BubbleGill")
		table.insert(self.bubbles, emitter(a, { Texture = TEX.bubble, Rate = 1.2, Lifetime = NumberRange.new(2.5, 4),
			Speed = NumberRange.new(1, 2.5), SpreadAngle = Vector2.new(25, 25), Acceleration = V(0, 2.2, 0), Drag = 0.6,
			Size = seq(0, 0.25, 0.5, 0.55, 1, 0.8), Transparency = seq(0, 0.35, 0.8, 0.5, 1, 1), Color = cseq(Color3.fromRGB(210, 240, 255)),
			LightEmission = 0.3, EmissionDirection = Enum.NormalId.Top }))
	end
	local blow = att("Body1", P.BLOW, "BubbleStream")
	self.stream = emitter(blow, { Texture = TEX.bubble, Rate = 2.5, Lifetime = NumberRange.new(5, 7), Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(12, 12), Acceleration = V(0, 1.6, 0), Drag = 0.25, EmissionDirection = Enum.NormalId.Top,
		Size = seq(0, 0.5, 0.4, 1.1, 1, 1.6), Transparency = seq(0, 0.3, 0.85, 0.45, 1, 1), RotSpeed = NumberRange.new(-20, 20),
		Color = cseq(Color3.fromRGB(205, 238, 255)), LightEmission = 0.35 })

	-- caustic shimmer: flickering light specks locked to the back + a soft wavering light
	local back = field("Body2", P.BACK + V(0, 0.4, 0), V(8, 0.3, 26), "CausticField")
	emitter(back, { Texture = TEX.spark, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Rate = 30, Lifetime = NumberRange.new(0.5, 1.2), Speed = NumberRange.new(0, 0.2), LockedToPart = true,
		Size = seq(0, 0, 0.4, 1.3, 1, 0), Transparency = seq(0, 1, 0.3, 0.45, 1, 1), Color = cseq(Color3.fromRGB(170, 235, 255), Color3.fromRGB(230, 255, 250)),
		LightEmission = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40) })
	local light = Instance.new("PointLight"); light.Color = Color3.fromRGB(150, 220, 255); light.Range = 18; light.Brightness = 0.6; light.Shadows = false
	light.Parent = back; table.insert(self.made, light)

	-- tiny fish school: particles locked to an anchored shell that turns around the shark
	local school = Instance.new("Part"); school.Name = "SchoolField"; school.Size = V(30, 9, 34); school.Transparency = 1
	school.Anchored = true; school.CanCollide = false; school.CanQuery = false; school.CanTouch = false; school.CastShadow = false
	school.Parent = model; table.insert(self.made, school)
	local body = find("Body2")
	for i, c in { Color3.fromRGB(200, 215, 230), Color3.fromRGB(160, 190, 215) } do
		emitter(school, { Texture = TEX.spark, Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, Rate = 14, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.2, 0.8),
			LockedToPart = true, Size = seq(0, 0, 0.1, 0.32, 0.9, 0.28, 1, 0), Squash = seq(0, -1.2, 1, -1.2), Transparency = seq(0, 0.15, 1, 0.4),
			Color = cseq(c), LightEmission = 0.2 + i * 0.1, Rotation = NumberRange.new(-15, 15) })
	end
	local t0 = os.clock()
	table.insert(self.conns, RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		school.CFrame = CFrame.new(body.Position) * model:GetPivot().Rotation * CFrame.Angles(0, t * 0.35, 0) * CFrame.new(0, math.sin(t * 0.5) * 1.2, 0)
		light.Brightness = 0.45 + 0.25 * math.noise(t * 2.3, 0.5)
	end))

	-- fin / tail trails while swimming
	local function trail(bone, a, b, w)
		local a0, a1 = att(bone, a, "TrailTip"), att(bone, b, "TrailRoot")
		local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.7; tr.MinLength = 0.1
		tr.Color = cseq(Color3.fromRGB(190, 235, 255)); tr.Transparency = seq(0, 0.55, 1, 1); tr.WidthScale = seq(0, w, 1, 0.2)
		tr.LightEmission = 0.4; tr.FaceCamera = true; tr.Parent = a0; table.insert(self.made, tr); table.insert(self.trails, tr)
	end
	trail("TailFin", P.TAIL_TOP, P.TAIL_TOP_IN, 1); trail("TailFin", P.TAIL_BOT, P.TAIL_BOT_IN, 0.8)
	trail("Pec.L", P.PEC_L, P.PEC_L_IN, 0.7); trail("Pec.R", P.PEC_R, P.PEC_R_IN, 0.7)

	-- FilterFeed: plankton + krill sucked from a shell in front of the mouth into it
	local feed = field("Head", P.FIELD, V(12, 7, 9), "PlanktonField")
	self.plankton = emitter(feed, { Texture = TEX.spark, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Rate = 0, Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(5, 9),
		Size = seq(0, 0.12, 0.8, 0.2, 1, 0), Transparency = seq(0, 0.6, 0.2, 0.1, 1, 0.5), Color = cseq(Color3.fromRGB(200, 255, 210), Color3.fromRGB(255, 250, 210)),
		LightEmission = 0.8 })
	self.krill = emitter(feed, { Texture = TEX.square, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Rate = 0, Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(4, 7),
		Size = seq(0, 0.14, 1, 0.08), Transparency = seq(0, 0.5, 0.3, 0, 1, 0.6), Color = cseq(Color3.fromRGB(255, 140, 150)),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-200, 200), LightEmission = 0.4 })
	local m = att("Head", P.MOUTH, "Mouth")
	self.gulp = emitter(m, { Texture = TEX.bubble, Rate = 0, Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(70, 50), Acceleration = V(0, 3, 0), Drag = 1, Size = seq(0, 0.3, 1, 0.9),
		Transparency = seq(0, 0.3, 1, 1), Color = cseq(Color3.fromRGB(215, 240, 255)), EmissionDirection = Enum.NormalId.Front })
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
end

function VFX:Signature()   -- times match the FilterFeed clip (3.2 s): jaw opens 0.45-0.72 s, gulp at ~2.0 s
	local token = {}; self.token = token
	task.delay(0.5, function()
		if self.token ~= token or not self.plankton.Parent then return end
		self.plankton.Rate, self.krill.Rate = 160, 45
		for _, b in self.bubbles do b:Emit(10) end
	end)
	task.delay(2.0, function()
		if self.token ~= token or not self.plankton.Parent then return end
		self.plankton.Rate, self.krill.Rate = 0, 0
		self.gulp:Emit(18); self.stream:Emit(6)
	end)
end

function VFX:Destroy()
	self.token = nil
	for _, c in self.conns do c:Disconnect() end
	for i = #self.made, 1, -1 do local o = self.made[i]; if o.Parent then o:Destroy() end end
	table.clear(self.made); table.clear(self.trails)
end

return VFX

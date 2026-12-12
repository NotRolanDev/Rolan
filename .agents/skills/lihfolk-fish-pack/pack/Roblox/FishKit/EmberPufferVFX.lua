-- EmberPufferVFX (ModuleScript). Built-in textures only (rbxasset://textures/particles/*).
-- local fx = require(this).attach(model)   -- model = the imported EmberPuffer (MeshParts named <Bone> or EmberPuffer_<Bone>)
-- fx:Signature()       -- call together with the PuffUp clip (burst lands on the inflate, ~0.45 s in; smoke bubbles on the deflate)
-- fx:SetSwimming(bool) -- fin trails on/off
-- fx:Destroy()
local VFX = {}
VFX.__index = VFX

local TEX = "rbxasset://textures/particles/"
local EMBER = Color3.fromRGB(255, 140, 40)
local YELLOW = Color3.fromRGB(255, 226, 110)
local RED = Color3.fromRGB(200, 40, 20)

local function find(model, bone)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == bone or d.Name:sub(-#bone - 1) == "_" .. bone) then
			return d
		end
	end
end

local function seq(...)
	local a, ks = { ... }, {}
	for i = 1, #a, 2 do
		table.insert(ks, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return NumberSequence.new(ks)
end

local function cseq(...)
	local a, ks = { ... }, {}
	for i = 1, #a, 2 do
		table.insert(ks, ColorSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return ColorSequence.new(ks)
end

function VFX:_make(class, parent, props)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	table.insert(self.made, o)
	return o
end

-- attachment on `part`, offset given in MODEL axes (front = -Z, up = +Y), in studs
function VFX:_att(part, offset, name)
	local axes = self.model:GetPivot()
	local w = axes:VectorToWorldSpace(offset or Vector3.zero)
	return self:_make("Attachment", part, { Name = name, Position = part.CFrame:VectorToObjectSpace(w) })
end

function VFX.attach(model)
	local self = setmetatable({ model = model, made = {}, alive = true, trails = {} }, VFX)
	local body, head, fin = find(model, "Body1"), find(model, "Head"), find(model, "TailFin")
	assert(body and head and fin, "EmberPufferVFX: Body1 / Head / TailFin parts not found")
	local r = math.max(body.Size.X, body.Size.Y) / 2
	-- MeshParts named Neon_* (the ember spike tips, Neon_Embers<Ring><n>) glow
	self.neon = {}
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.neon[d] = d.Material
			d.Material = Enum.Material.Neon
		end
	end

	local aBody = self:_att(body, Vector3.zero, "FX_Body")
	local aTop = self:_att(body, Vector3.new(0, r * 0.9, 0.2), "FX_Top")
	local aMouth = self:_att(head, Vector3.new(0, -0.15, -head.Size.Z * 0.45), "FX_Mouth")

	-- bubbles: slow trickle from the mouth + a small burst every few seconds
	local bubble = {
		Texture = TEX .. "forcefield_glow_main.dds", Color = ColorSequence.new(Color3.fromRGB(200, 240, 255)),
		LightEmission = 0.4, Size = seq(0, 0.06, 0.5, 0.14, 1, 0.18), Transparency = seq(0, 0.15, 0.8, 0.35, 1, 1),
		Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(0.6, 1.4), SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, 2.6, 0), Drag = 1.2, RotSpeed = NumberRange.new(-40, 40), EmissionDirection = Enum.NormalId.Front,
	}
	bubble.Rate = 2.5
	self.bubbles = self:_make("ParticleEmitter", aMouth, bubble)
	bubble.Rate = 0
	bubble.Speed = NumberRange.new(1.5, 3)
	self.bubbleBurst = self:_make("ParticleEmitter", aMouth, bubble)
	task.spawn(function()
		while self.alive do
			task.wait(3 + math.random() * 4)
			if self.alive then self.bubbleBurst:Emit(math.random(5, 9)) end
		end
	end)

	-- ember sparks drifting off the skin
	self.sparks = self:_make("ParticleEmitter", body, {
		Texture = TEX .. "fire_sparks_main.dds", Color = cseq(0, YELLOW, 1, EMBER), LightEmission = 1,
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, Rate = 6, Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(0.4, 1.4), Acceleration = Vector3.new(0, 1.5, 0), Size = seq(0, 0.14, 1, 0),
		Transparency = seq(0, 0, 1, 0.6), Drag = 1,
	})
	-- heat shimmer: very faint warm haze rising off the back
	self:_make("ParticleEmitter", aTop, {
		Texture = TEX .. "smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 180, 110)), LightEmission = 0.3,
		Rate = 4, Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(0.3, 0.7), SpreadAngle = Vector2.new(30, 30),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 0.8, 0), Size = seq(0, 0.8, 1, 2),
		Transparency = seq(0, 1, 0.3, 0.88, 1, 1), RotSpeed = NumberRange.new(-30, 30), Rotation = NumberRange.new(0, 360),
	})
	-- little smoke bubbles puffing off the back now and then
	self.smoke = self:_make("ParticleEmitter", aTop, {
		Texture = TEX .. "smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(70, 60, 62)), LightEmission = 0,
		Rate = 0.8, Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(0.5, 1), SpreadAngle = Vector2.new(20, 20),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 1.2, 0), Size = seq(0, 0.12, 1, 0.34),
		Transparency = seq(0, 0.35, 1, 1),
	})
	self:_make("PointLight", body, { Color = EMBER, Range = 7, Brightness = 0.9, Shadows = false })

	-- fin trails (tail + both pectorals)
	local function trail(part, half, w, col)
		local a0 = self:_att(part, Vector3.new(0, half, 0), "FX_Trail0")
		local a1 = self:_att(part, Vector3.new(0, -half, 0), "FX_Trail1")
		table.insert(self.trails, self:_make("Trail", part, {
			Attachment0 = a0, Attachment1 = a1, Lifetime = 0.25, LightEmission = 0.6, FaceCamera = false,
			Color = cseq(0, col, 1, RED), Transparency = seq(0, 0.35, 1, 1), WidthScale = seq(0, 1, 1, w),
		}))
	end
	trail(fin, fin.Size.Y * 0.42, 0.2, EMBER)
	for _, s in { "PecL", "PecR" } do
		local p = find(model, s)
		if p then trail(p, p.Size.Y * 0.35, 0.1, YELLOW) end
	end

	-- signature pieces (idle until :Signature)
	self.burst = self:_make("ParticleEmitter", aBody, {
		Texture = TEX .. "fire_main.dds", Color = cseq(0, YELLOW, 0.5, EMBER, 1, RED), LightEmission = 1, Rate = 0,
		Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(6, 10), SpreadAngle = Vector2.new(180, 180),
		Drag = 6, Size = seq(0, 0.6, 0.4, 1.4, 1, 0), Transparency = seq(0, 0, 1, 1), RotSpeed = NumberRange.new(-200, 200),
	})
	self.flash = self:_make("ParticleEmitter", aBody, {
		Texture = TEX .. "explosion01_core_main.dds", Color = ColorSequence.new(YELLOW), LightEmission = 1, Rate = 0,
		Lifetime = NumberRange.new(0.25), Speed = NumberRange.new(0), Size = seq(0, r * 1.4, 1, r * 3.2), Transparency = seq(0, 0.1, 1, 1),
	})
	self.ring = self:_make("ParticleEmitter", aBody, {
		Texture = TEX .. "explosion01_shockwave_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 200, 90)), LightEmission = 1,
		Rate = 0, Lifetime = NumberRange.new(0.4), Speed = NumberRange.new(0), Size = seq(0, r * 1.5, 1, r * 5.5), Transparency = seq(0, 0, 1, 1),
	})
	self.spikeFlash = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name:find("Spike") and not d.Name:find("Neon_") then
			table.insert(self.spikeFlash, self:_make("ParticleEmitter", self:_att(d, Vector3.zero, "FX_Spike"), {
				Texture = TEX .. "sparkles_main.dds", Color = ColorSequence.new(YELLOW), LightEmission = 1, Rate = 0,
				Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180),
				Size = seq(0, 0.5, 1, 0), Transparency = seq(0, 0, 1, 1),
			}))
		end
	end
	self.light = self:_make("PointLight", body, { Color = YELLOW, Range = 14, Brightness = 0, Shadows = false })
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
end

function VFX:Signature()
	task.delay(0.45, function() -- the inflate (PuffUp frames 14-26)
		if not self.alive then return end
		self.flash:Emit(1)
		self.burst:Emit(18)
		self.ring:Emit(1)
		for _, e in self.spikeFlash do e:Emit(3) end
		self.bubbleBurst:Emit(10)
		self.sparks.Rate = 30
		self.light.Brightness = 4
		game:GetService("TweenService"):Create(self.light, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	end)
	task.delay(2.1, function() -- the deflate (frame ~62): sputter out smoke bubbles
		if not self.alive then return end
		self.sparks.Rate = 6
		self.smoke:Emit(10)
		self.bubbleBurst:Emit(12)
	end)
end

function VFX:Destroy()
	self.alive = false
	for part, mat in self.neon do
		if part.Parent then part.Material = mat end
	end
	for i = #self.made, 1, -1 do
		if self.made[i] then self.made[i]:Destroy() end
	end
	self.made = {}
end

return VFX

-- BloodPiranhaVFX (ModuleScript)
--   local fx = VFX.attach(model, { swarm = true })   -- swarm is optional
--   fx:SetSwimming(true)   -- fin / tail / eye trails on, faster bubble trickle
--   fx:Signature()         -- call when the Frenzy clip starts: 3 bites -> splashes, shockwave puffs, faint red water tint
--   fx:Destroy()
-- Anchors are found by name: Bones EyeL / EyeR / Mouth / TailTipU / TailTipD (imported with the GLB), else the
-- matching MeshPart ("BloodPiranha_Head", "...TailFin"). Built-in particle textures and plain colours only.
-- Every BasePart named Neon_* (e.g. Neon_Eyes, the glowing irises) is set to Material Neon; Destroy() restores it.
local RunService = game:GetService("RunService")
local VFX = {}
VFX.__index = VFX

local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
}
local RED, HOT = Color3.fromRGB(255, 42, 26), Color3.fromRGB(255, 178, 122)
local FOAM, BUBBLE = Color3.fromRGB(225, 245, 255), Color3.fromRGB(190, 236, 255)
local SILVER = Color3.fromRGB(196, 204, 214)
local BITES = { 0.5000, 0.8000, 1.1000 } -- seconds into Frenzy where the jaw slams shut

local function ns(a, b) return NumberSequence.new(a, b) end
local function ns3(a, b, c)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, b), NumberSequenceKeypoint.new(1, c) })
end

local function find(model, name)
	local part
	for _, d in model:GetDescendants() do
		if d.Name == name or d.Name:sub(-#name - 1) == "_" .. name then
			if d:IsA("Bone") then return d end
			if d:IsA("BasePart") and not part then part = d end
		end
	end
	return part
end

-- an Attachment-like anchor: the Bone itself, or a new Attachment in the part
function VFX:_anchor(name, offset)
	local host = find(self.model, name)
	if not host then return nil end
	if host:IsA("Bone") and not offset then return host end
	local a = Instance.new(host:IsA("Bone") and "Bone" or "Attachment") -- a child Bone follows its parent Bone
	a.Name = "VFX_" .. name
	a.Position = offset or Vector3.zero
	a.Parent = host
	table.insert(self.made, a)
	return a
end

function VFX:_add(class, parent, props)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	table.insert(self.made, o)
	return o
end

function VFX:_trail(a0, a1, color, life, width)
	if not (a0 and a1) then return end
	local t = self:_add("Trail", a0, { Attachment0 = a0, Attachment1 = a1, Color = color, LightEmission = 1, LightInfluence = 0,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		WidthScale = ns(width or 1, 0), Lifetime = life, MinLength = 0.05, FaceCamera = true, Enabled = false })
	table.insert(self.trails, t)
	return t
end

function VFX.attach(model, opts)
	opts = opts or {}
	local self = setmetatable({ model = model, made = {}, trails = {}, lights = {}, conns = {}, neon = {} }, VFX)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:sub(1, 5) == "Neon_" or d.Name:find("_Neon_", 1, true)) then
			self.neon[d] = d.Material
			d.Material = Enum.Material.Neon
		end
	end
	local mouth = self:_anchor("Mouth")
	local body = find(model, "Body1")
	if body and body:IsA("Bone") then body = body.Parent end -- want the part for volume emitters
	if not (body and body:IsA("BasePart")) then body = model:FindFirstChildWhichIsA("BasePart", true) end

	-- eyes: red light + soft halo; eye trails stream back while swimming
	for _, side in { "EyeL", "EyeR" } do
		local eye = self:_anchor(side)
		if eye then
			table.insert(self.lights, self:_add("PointLight", eye, { Color = RED, Range = 3.5, Brightness = 1.4, Shadows = false }))
			self:_add("ParticleEmitter", eye, { Texture = TEX.glow, Color = ColorSequence.new(HOT, RED), LightEmission = 1, LightInfluence = 0,
				Size = ns(0.55, 0.75), Transparency = ns3(0.45, 0.3, 1), Lifetime = NumberRange.new(0.25), Rate = 10,
				Speed = NumberRange.new(0), LockedToPart = true, ZOffset = 0.5 })
			local tip = self:_anchor(side, Vector3.new(0, 0.07, 0))
			self:_trail(eye, tip, ColorSequence.new(HOT, RED), 0.28, 1)
		end
	end

	-- tail-sweep trail between the lobe tips (silver -> red), and short fin trails
	self:_trail(self:_anchor("TailTipU"), self:_anchor("TailTipD"), ColorSequence.new(SILVER, RED), 0.18, 1)

	-- bubbles: a slow trickle from the mouth, plus a small rising burst on demand
	if mouth then
		local bub = { Texture = TEX.glow, Color = ColorSequence.new(BUBBLE), LightEmission = 0.3, LightInfluence = 0.6,
			Size = ns(0.08, 0.22), Transparency = ns3(0.25, 0.35, 1), Lifetime = NumberRange.new(1.5, 2.5),
			Speed = NumberRange.new(0.8, 1.6), Acceleration = Vector3.new(0, 2.5, 0), SpreadAngle = Vector2.new(25, 25),
			Drag = 0.6, EmissionDirection = Enum.NormalId.Top, Rate = 1.2 }
		self.bubbles = self:_add("ParticleEmitter", mouth, bub)
		bub.Rate = 0; bub.Speed = NumberRange.new(1.5, 3.5); bub.SpreadAngle = Vector2.new(70, 70)
		self.bubbleBurst = self:_add("ParticleEmitter", mouth, bub)

		-- Frenzy pieces (Rate 0, fired by Signature)
		self.splash = self:_add("ParticleEmitter", mouth, { Texture = TEX.smoke, Color = ColorSequence.new(FOAM), LightEmission = 0.4, LightInfluence = 0.5,
			Size = ns3(0.15, 0.45, 0.6), Transparency = ns3(0.2, 0.45, 1), Lifetime = NumberRange.new(0.25, 0.45), Rate = 0,
			Speed = NumberRange.new(5, 9), SpreadAngle = Vector2.new(75, 75), Drag = 6, Acceleration = Vector3.new(0, 2, 0),
			EmissionDirection = Enum.NormalId.Front, RotSpeed = NumberRange.new(-180, 180), Rotation = NumberRange.new(0, 360) })
		self.droplets = self:_add("ParticleEmitter", mouth, { Texture = TEX.spark, Color = ColorSequence.new(FOAM), LightEmission = 0.8, LightInfluence = 0,
			Size = ns(0.18, 0), Transparency = ns(0, 1), Lifetime = NumberRange.new(0.2, 0.4), Rate = 0,
			Speed = NumberRange.new(6, 11), SpreadAngle = Vector2.new(90, 90), Drag = 5 })
		self.shock = self:_add("ParticleEmitter", mouth, { Texture = TEX.ring, Color = ColorSequence.new(FOAM), LightEmission = 0.6, LightInfluence = 0,
			Size = ns(0.3, 2.6), Transparency = ns(0.15, 1), Lifetime = NumberRange.new(0.28), Rate = 0, Speed = NumberRange.new(0),
			ZOffset = 1, Orientation = Enum.ParticleOrientation.FacingCamera })
		self.tint = self:_add("ParticleEmitter", mouth, { Texture = TEX.smoke, Color = ColorSequence.new(Color3.fromRGB(150, 14, 12)), LightEmission = 0, LightInfluence = 1,
			Size = ns(0.8, 2.4), Transparency = ns3(0.86, 0.88, 1), Lifetime = NumberRange.new(0.9, 1.3), Rate = 0,
			Speed = NumberRange.new(0.3, 0.8), SpreadAngle = Vector2.new(180, 180), Drag = 2, RotSpeed = NumberRange.new(-20, 20) })
	end

	-- swarm: dark shadow-fish darting on a loose orbit around this one
	if opts.swarm and body then
		local orbit = {}
		for k = 1, 3 do
			local a = self:_add("Attachment", body, { Name = "VFX_Swarm" .. k })
			local e = self:_add("ParticleEmitter", a, { Texture = TEX.smoke, Color = ColorSequence.new(Color3.fromRGB(28, 26, 30)), LightEmission = 0, LightInfluence = 0.4,
				Size = ns3(0.25, 0.4, 0.3), Squash = NumberSequence.new(1.1), Transparency = ns3(1, 0.35, 1),
				Lifetime = NumberRange.new(0.7, 1.2), Rate = 9, Speed = NumberRange.new(2.5, 4), SpreadAngle = Vector2.new(14, 14),
				Orientation = Enum.ParticleOrientation.VelocityParallel, EmissionDirection = Enum.NormalId.Front, Drag = 0.5 })
			table.insert(orbit, { att = a, phase = k * math.pi * 2 / 3, r = 3.2 + k * 0.5, h = (k - 2) * 0.6 })
			if k == 1 then
				self:_add("ParticleEmitter", a, { Texture = TEX.spark, Color = ColorSequence.new(SILVER), LightEmission = 0.5, LightInfluence = 0.5,
					Size = ns(0.12, 0), Transparency = ns(0.3, 1), Lifetime = NumberRange.new(0.3, 0.6), Rate = 4, Speed = NumberRange.new(2, 3) })
			end
		end
		local t = 0
		table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
			t += dt
			for i, o in orbit do
				local ang = t * (1.4 + i * 0.25) + o.phase
				local r = o.r + 0.6 * math.sin(t * 1.7 + i)
				o.att.CFrame = CFrame.Angles(0, ang, 0) * CFrame.new(r, o.h + 0.4 * math.sin(t * 2.3 + i), 0) -- -Z (Front) = orbit tangent
			end
		end))
	end

	-- eye pulse; boost spikes on each bite
	self.boost, self.t = 0, 0
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		self.t += dt
		self.boost = math.max(0, self.boost - dt * 4)
		for _, l in self.lights do
			l.Brightness = 1.2 + 0.4 * math.sin(self.t * 5) + 4 * self.boost
			l.Range = 3.5 + 3 * self.boost
		end
	end))
	return self
end

function VFX:SetSwimming(on)
	for _, t in self.trails do t.Enabled = on end
	if self.bubbles then self.bubbles.Rate = on and 2.5 or 1.2 end
end

local function bitefx(self, k)
	self.boost = 1
	if self.splash then self.splash:Emit(6 + k * 2) end
	if self.droplets then self.droplets:Emit(8 + k * 3) end
	if self.shock then self.shock:Emit(1) end
	if self.tint then self.tint:Emit(1) end
	if self.bubbleBurst then self.bubbleBurst:Emit(4) end
end

-- Frenzy: bubble burst on the wind-up, then a splash + shockwave puff on each of the 3 bites
function VFX:Signature(speed)
	speed = speed or 1
	if self.bubbleBurst then self.bubbleBurst:Emit(6) end
	for k, t in BITES do
		task.delay(t / speed, function()
			if self.conns[1] then bitefx(self, k) end
		end)
	end
end

function VFX:Destroy()
	for _, c in self.conns do c:Disconnect() end
	table.clear(self.conns)
	for part, m in self.neon do if part.Parent then part.Material = m end end
	table.clear(self.neon)
	for i = #self.made, 1, -1 do
		local o = self.made[i]
		if o and o.Parent then o:Destroy() end
	end
	table.clear(self.made); table.clear(self.trails); table.clear(self.lights)
end

return VFX

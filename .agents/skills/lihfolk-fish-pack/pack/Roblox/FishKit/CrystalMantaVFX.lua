--!nonstrict
-- CrystalMantaVFX (ModuleScript). Client-side effects for the Crystal Manta.
--   local fx = require(path.CrystalMantaVFX).attach(model)
--   fx:Signature()  -- with the Barrel clip: crystal shard burst + two shock rings + flash + longer trails
--   fx:Destroy()
-- Sets every MeshPart named Neon_* (the crystal meshes, Neon_Crystals_<Bone>) to Material Neon.
-- Finds parts by bone name: a BasePart named "<Bone>" or "*_<Bone>" (the GLB import names them CrystalManta_<Bone>).
-- Textures: built-in rbxasset://textures/particles/* only.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local AMY = Color3.fromRGB(180, 140, 255)
local ICE = Color3.fromRGB(159, 243, 255)
local LAV = Color3.fromRGB(150, 120, 255)
local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	shard = "rbxasset://textures/particles/fire_sparks_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
}

local VFX = {}
VFX.__index = VFX

local function seq(a: number, b: number) return NumberSequence.new(a, b) end
local function cseq(a: Color3, b: Color3) return ColorSequence.new(a, b) end

local function findPart(model: Instance, bone: string): BasePart?
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 5) ~= "Neon_" and (d.Name == bone or string.sub(d.Name, -(#bone + 1)) == "_" .. bone) then
			return d
		end
	end
	return nil
end

function VFX.attach(model: Model)
	local self = setmetatable({ model = model, made = {} :: { Instance }, conns = {} :: { RBXScriptConnection }, trails = {} :: { Trail }, alive = true }, VFX)
	local function keep<T>(i: T): T table.insert(self.made, i :: any) return i end
	local centre = model:GetPivot().Position
	local function att(part: BasePart?, offset: Vector3, name: string): Attachment?
		if not part then return nil end
		local a = keep(Instance.new("Attachment"))
		a.Name = name
		a.Position = offset
		a.Parent = part
		return a
	end
	-- offset to the outer (far from the model centre) end of a part along its local X
	local function outer(part: BasePart, k: number): Vector3
		local side = part.CFrame:PointToObjectSpace(centre).X > 0 and -1 or 1
		return Vector3.new(side * part.Size.X * k, 0, 0)
	end

	local head, body1 = findPart(model, "Head"), findPart(model, "Body1")

	-- glowing crystal meshes (Neon_Crystals_<Bone>) render as Neon; old material kept for :Destroy()
	self.neon = {}
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") and string.sub(d.Name, 1, 5) == "Neon_" then
			self.neon[d] = d.Material
			d.Material = Enum.Material.Neon
		end
	end

	-- bubbles: slow trickle from the mouth + a small rising burst every few seconds
	local mouth = head and att(head, Vector3.new(0, -0.3, -head.Size.Z * 0.45), "MantaMouth")
	if mouth then
		local function bubbles(rate: number)
			local e = keep(Instance.new("ParticleEmitter"))
			e.Texture = TEX.glow
			e.Color = cseq(Color3.fromRGB(215, 240, 255), ICE)
			e.LightEmission = 0.4
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(0.7, 0.42), NumberSequenceKeypoint.new(1, 0) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(1.4, 2.4)
			e.Speed = NumberRange.new(1.5, 3)
			e.Acceleration = Vector3.new(0, 4, 0)
			e.SpreadAngle = Vector2.new(25, 25)
			e.EmissionDirection = Enum.NormalId.Top
			e.Rate = rate
			e.Parent = mouth
			return e
		end
		bubbles(3)
		local burst = bubbles(0)
		task.spawn(function()
			while self.alive do
				task.wait(2.2 + math.random() * 1.6)
				if self.alive and burst.Parent then burst:Emit(math.random(6, 10)) end
			end
		end)
		self.bubbleBurst = burst
	end

	-- wingtip + tail tip trails (show while the manta moves)
	local function trail(part: BasePart?, k: number, colA: Color3, colB: Color3, life: number, width: number)
		if not part then return end
		local o = outer(part, k)
		local a0, a1 = att(part, o + Vector3.new(0, width, 0), "TrailTop"), att(part, o - Vector3.new(0, width, 0), "TrailBot")
		local t = keep(Instance.new("Trail"))
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = cseq(colA, colB)
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		t.WidthScale = seq(1, 0)
		t.Lifetime = life
		t.MinLength = 0.05
		t.LightEmission = 0.7
		t.Parent = part
		t:SetAttribute("BaseLife", life)
		table.insert(self.trails, t)
	end
	trail(findPart(model, "Wing3.L"), 0.45, ICE, LAV, 0.55, 0.3)
	trail(findPart(model, "Wing3.R"), 0.45, ICE, LAV, 0.55, 0.3)
	local tailFin = findPart(model, "TailFin")
	if tailFin then
		local a0 = att(tailFin, Vector3.new(0, 0.15, tailFin.Size.Z * 0.45), "TailTrailTop")
		local a1 = att(tailFin, Vector3.new(0, -0.15, tailFin.Size.Z * 0.45), "TailTrailBot")
		local t = keep(Instance.new("Trail"))
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = cseq(AMY, LAV)
		t.Transparency = seq(0.35, 1)
		t.Lifetime = 0.35
		t.LightEmission = 0.6
		t.Parent = tailFin
		t:SetAttribute("BaseLife", 0.35)
		table.insert(self.trails, t)
	end

	-- shimmering crystal glints: twinkles over the spine and every wing segment
	local function glints(part: BasePart?, rate: number)
		if not part then return end
		local e = keep(Instance.new("ParticleEmitter"))
		e.Texture = TEX.spark
		e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, ICE), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, AMY) })
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.3, 0.6)
		e.Speed = NumberRange.new(0, 0.4)
		e.Rotation = NumberRange.new(0, 360)
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = rate
		e.Parent = part
	end
	glints(body1, 5)
	glints(head, 1.5)
	for _, s in { "L", "R" } do
		for i = 1, 3 do glints(findPart(model, ("Wing%d.%s"):format(i, s)), 1.4) end
	end

	-- soft glow + light shafts rising from the spine crystals
	if body1 then
		local light = keep(Instance.new("PointLight"))
		light.Color = LAV
		light.Range = 14
		light.Brightness = 1.4
		light.Shadows = false
		light.Parent = body1
		self.light = light
		local base = att(body1, Vector3.new(0, body1.Size.Y * 0.35, -0.4), "CrystalBase")
		for i, col in { AMY, ICE } do
			local top = att(body1, Vector3.new((i - 1.5) * 1.2, body1.Size.Y * 0.35 + 7, 0.6), "ShaftTop")
			local b = keep(Instance.new("Beam"))
			b.Attachment0, b.Attachment1 = base, top
			b.Texture = TEX.glow
			b.Color = cseq(col, col)
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
			b.Width0, b.Width1 = 1.2, 3.6
			b.LightEmission = 1
			b.FaceCamera = true
			b.Segments = 4
			b.Parent = body1
		end
		local t0 = os.clock()
		table.insert(self.conns, RunService.Heartbeat:Connect(function()
			local t = os.clock() - t0
			light.Brightness = 1.2 + 0.35 * math.sin(t * 2.1) + 0.15 * math.sin(t * 5.3)
		end))
		self.core = att(body1, Vector3.new(0, 0, 0), "MantaCore")
	end
	return self
end

function VFX:Signature()
	local core: Attachment? = self.core
	if not core or not self.alive then return end
	-- crystal shard burst
	local shards = Instance.new("ParticleEmitter")
	shards.Texture = TEX.shard
	shards.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, AMY), ColorSequenceKeypoint.new(0.5, ICE), ColorSequenceKeypoint.new(1, AMY) })
	shards.LightEmission = 1
	shards.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	shards.Lifetime = NumberRange.new(0.6, 1.2)
	shards.Speed = NumberRange.new(16, 30)
	shards.Drag = 4
	shards.SpreadAngle = Vector2.new(180, 180)
	shards.Rotation = NumberRange.new(0, 360)
	shards.RotSpeed = NumberRange.new(-360, 360)
	shards.Rate = 0
	shards.Parent = core
	shards:Emit(45)
	-- two shock rings around the body, facing the swim direction
	local function ring(col: Color3, size: number, delay: number)
		task.delay(delay, function()
			if not core.Parent then return end
			local r = Instance.new("ParticleEmitter")
			r.Texture = TEX.ring
			r.Color = cseq(col, col)
			r.LightEmission = 1
			r.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			r.EmissionDirection = Enum.NormalId.Front
			r.Speed = NumberRange.new(0.01)
			r.SpreadAngle = Vector2.zero
			r.Lifetime = NumberRange.new(0.7)
			r.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, size) })
			r.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
			r.Rate = 0
			r.Parent = core
			r:Emit(1)
			task.delay(1, function() r:Destroy() end)
		end)
	end
	ring(AMY, 26, 0)
	ring(ICE, 18, 0.15)
	-- flash
	local light: PointLight? = self.light
	if light then
		local flash = Instance.new("PointLight")
		flash.Color = ICE
		flash.Range = 22
		flash.Brightness = 7
		flash.Parent = light.Parent
		TweenService:Create(flash, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
		task.delay(0.9, function() flash:Destroy() end)
	end
	if self.bubbleBurst then self.bubbleBurst:Emit(16) end
	-- longer, brighter trails for the length of the Barrel clip (3.6 s)
	for _, t in self.trails do t.Lifetime = (t:GetAttribute("BaseLife") :: number) * 2.4 end
	task.delay(3.6, function()
		for _, t in self.trails do if t.Parent then t.Lifetime = t:GetAttribute("BaseLife") :: number end end
	end)
	task.delay(1.4, function() shards:Destroy() end)
end

function VFX:Destroy()
	self.alive = false
	for part, mat in self.neon or {} do
		if part.Parent then part.Material = mat end
	end
	for _, c in self.conns do c:Disconnect() end
	for i = #self.made, 1, -1 do
		local m = self.made[i]
		if m.Parent then m:Destroy() end
	end
	table.clear(self.made)
	table.clear(self.trails)
end

return VFX

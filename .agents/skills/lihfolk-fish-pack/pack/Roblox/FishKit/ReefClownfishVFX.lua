-- ReefClownfishVFX (ModuleScript). Built-in particle textures only.
-- local fx = require(this).attach(model)   -- model = imported ReefClownfish (Bones keep the Blender names)
-- fx:SetSwimming(true/false)  -- trail + faster bubble trickle while the Swim clip plays
-- fx:Signature()              -- call when the Dart clip starts: sparkle pop at 0.27 s (launch) and 0.85 s (spin)
-- fx:Destroy()
local Debris = game:GetService("Debris")
local TEX = {
	glow = "rbxasset://textures/particles/forcefield_glow_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
}
local ORANGE, PINK, TIP = Color3.fromRGB(255, 140, 50), Color3.fromRGB(255, 120, 235), Color3.fromRGB(255, 158, 243)
local VFX = {}
VFX.__index = VFX

local function find(model, name)
	local o = model:FindFirstChild(name, true)
	if o and (o:IsA("Attachment") or o:IsA("BasePart")) then return o end
	return nil
end
local function ns(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end

function VFX.attach(model)
	local self = setmetatable({ inst = {}, model = model }, VFX)
	local function own(i) table.insert(self.inst, i); return i end
	local function anchor(parent, name)      -- a Bone is an Attachment; on a BasePart we add (and own) an Attachment
		if parent:IsA("Attachment") then return parent end
		local a = own(Instance.new("Attachment")); a.Name = name; a.Parent = parent; return a
	end
	local mouthHost = find(model, "BubbleMouth") or find(model, "Head") or model.PrimaryPart
	local mouth = mouthHost and anchor(mouthHost, "FxMouth")

	-- bubbles: slow trickle + burst
	local function bubbles(rate)
		local e = Instance.new("ParticleEmitter")
		e.Texture = TEX.glow
		e.Color = ColorSequence.new(Color3.fromRGB(215, 245, 255))
		e.LightEmission = 0.4
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Size = ns(0.06, 0.12)
		e.Lifetime = NumberRange.new(1.2, 2.2)
		e.Speed = NumberRange.new(0.3, 0.8)
		e.SpreadAngle = Vector2.new(25, 25)
		e.Acceleration = Vector3.new(0, 1.6, 0)
		e.Drag = 1.5
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = rate
		return e
	end
	if mouth then
		self.trickle = own(bubbles(1.2)); self.trickle.Parent = mouth
		self.burst = own(bubbles(0)); self.burst.Speed = NumberRange.new(1, 2.2); self.burst.Size = ns(0.05, 0.16); self.burst.Parent = mouth
		self.burst:Emit(8)
	end

	-- tail trail (sheet between the fan tips) + thin pectoral wisps
	local top, bot = find(model, "TailTop"), find(model, "TailBot")
	if top and bot then
		local t = own(Instance.new("Trail"))
		t.Attachment0, t.Attachment1 = anchor(top, "FxTailTop"), anchor(bot, "FxTailBot")
		t.Color = ColorSequence.new(ORANGE, Color3.fromRGB(255, 255, 255))
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		t.Lifetime = 0.35; t.MinLength = 0.05; t.LightEmission = 0.5; t.FaceCamera = false
		t.WidthScale = ns(1, 0.2)
		t.Enabled = false; t.Parent = top
		self.trail = t
	end

	-- anemone: neon tips, soft glow motes rising from each tip, one pink light
	local tips = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name:match("Tent%d+Tip$") then
			d.Material = Enum.Material.Neon; d.Color = TIP
		elseif d.Name:match("^Tent%d+Tip$") and (d:IsA("Attachment") or d:IsA("BasePart")) then
			tips += 1
			local e = own(Instance.new("ParticleEmitter"))
			e.Texture = TEX.glow; e.Color = ColorSequence.new(TIP, PINK)
			e.LightEmission = 1; e.LightInfluence = 0
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.14), NumberSequenceKeypoint.new(1, 0) })
			e.Transparency = ns(0.2, 1)
			e.Lifetime = NumberRange.new(1.2, 2)
			e.Speed = NumberRange.new(0.05, 0.25); e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0, 0.35, 0)
			e.Rate = 1.5
			e.Parent = anchor(d, "FxTip")
			if tips % 4 == 1 then
				local l = own(Instance.new("PointLight")); l.Color = PINK; l.Range = 4; l.Brightness = 0.8; l.Shadows = false
				l.Parent = d
			end
		end
	end

	-- sparkle pop for the Dart
	local headHost = find(model, "Head") or mouthHost
	if headHost then
		local p = own(Instance.new("ParticleEmitter"))
		p.Texture = TEX.spark
		p.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 200)), ColorSequenceKeypoint.new(0.5, ORANGE), ColorSequenceKeypoint.new(1, PINK) })
		p.LightEmission = 1; p.LightInfluence = 0
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.15, 0.3), NumberSequenceKeypoint.new(1, 0) })
		p.Transparency = ns(0, 1)
		p.Lifetime = NumberRange.new(0.3, 0.55)
		p.Speed = NumberRange.new(3, 6); p.Drag = 6
		p.SpreadAngle = Vector2.new(180, 180)
		p.Rotation = NumberRange.new(0, 360); p.RotSpeed = NumberRange.new(-300, 300)
		p.Rate = 0
		p.Parent = anchor(headHost, "FxPop")
		self.pop = p
	end
	return self
end

function VFX:SetSwimming(on)
	self.swimming = on
	if self.trail then self.trail.Enabled = on end
	if self.trickle then self.trickle.Rate = on and 4 or 1.2 end
end

function VFX:Signature()
	local token = {}
	self.sigToken = token
	if self.trail then self.trail.Enabled = true end
	task.delay(0.27, function()
		if self.sigToken ~= token or not self.pop then return end
		self.pop:Emit(22)
		if self.burst then self.burst:Emit(10) end
		local host = self.pop.Parent
		if host then        -- quick flash
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 200, 120); l.Range = 6; l.Brightness = 3; l.Parent = host
			Debris:AddItem(l, 0.15)
		end
	end)
	task.delay(0.85, function()
		if self.sigToken ~= token or not self.pop then return end
		self.pop:Emit(12)
		if self.burst then self.burst:Emit(5) end
	end)
	task.delay(1.6, function()
		if self.sigToken == token and self.trail and not self.swimming then self.trail.Enabled = false end
	end)
end

function VFX:Destroy()
	self.sigToken = nil
	for i = #self.inst, 1, -1 do
		local o = self.inst[i]
		if o and o.Parent then o:Destroy() end
	end
	table.clear(self.inst)
end

return VFX

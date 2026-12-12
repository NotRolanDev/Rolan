-- FishTank: every fish in workspace.FishLineup.Fish swims in place (Swim loop, clownfish = Idle) and plays its
-- signature clip (the clip that is not Swim/Idle) with VFX every 10-18 s. Works for any fish that has <Name>Anim.
local RunService = game:GetService("RunService")
local kit = game:GetService("ReplicatedStorage"):WaitForChild("FishKit")
local FishPlayer = require(kit:WaitForChild("FishPlayer"))
local fishFolder = workspace:WaitForChild("FishLineup"):WaitForChild("Fish")

local BASE = { ReefClownfish = "Idle" }
local fish, bound = {}, {}

local function bind(m)
	if bound[m] then return end
	local anim = kit:FindFirstChild(m.Name .. "Anim")
	if not anim then return end
	local root = m.PrimaryPart or m:WaitForChild("RootPart", 30)
	if not root then return end
	bound[m] = true
	task.wait(0.5)
	m.PrimaryPart = root
	local f = { model = m, root = root, home = root.CFrame }
	f.player = FishPlayer.new(m, anim)
	f.base = BASE[m.Name] or "Swim"
	for name in f.player.Data.Clips do
		if name ~= "Swim" and name ~= "Idle" then f.sig = name end
	end
	f.player:Play(f.base, 0)
	local vm = kit:FindFirstChild(m.Name .. "VFX")
	if vm then
		local ok, h = pcall(function() return require(vm).attach(m, { glow = true }) end)
		if ok then f.vfx = h; pcall(function() if h.SetSwimming then h:SetSwimming(f.base == "Swim") end end) else warn("[FishTank] VFX", m.Name, h) end
	end
	f.nextSig = os.clock() + 3 + math.random() * 12
	fish[#fish + 1] = f
end
for _, m in fishFolder:GetChildren() do task.spawn(bind, m) end
fishFolder.ChildAdded:Connect(function(m) task.spawn(bind, m) end)

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	for _, f in fish do
		if not f.root.Parent then continue end
		local p = f.player
		if f.sig and now >= f.nextSig then
			f.nextSig = now + 10 + math.random() * 8
			p:Play(f.sig, 0.15)
			if f.vfx and f.vfx.Signature then task.spawn(pcall, f.vfx.Signature, f.vfx) end
		end
		local name, t, len = p:Playing()
		if name == f.sig and t and len and t >= len - 0.2 then p:Play(f.base, 0.35) end
		p:Step(dt)
		f.root.CFrame = f.home * (p.RootCF or CFrame.identity)
	end
end)

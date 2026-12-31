local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local function remote(name, class)
	local r = Instance.new(class or "RemoteEvent")
	r.Name = name
	r.Parent = RS
	return r
end
local function stats(player, list)
	local f = Instance.new("Folder")
	f.Name = "leaderstats"
	for k, v in list do
		local i = Instance.new("IntValue")
		i.Name = k
		i.Value = v
		i.Parent = f
	end
	f.Parent = player
end
local TextService = game:GetService("TextService")
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 0 }) end)
local function probe(n, f) local ok, e = pcall(f) if not ok then task.spawn(function() error("PROBE " .. n .. ": " .. tostring(e), 0) end) end end
task.spawn(function()
	local p = Players.PlayerAdded:Wait()
	local char = p.Character or p.CharacterAdded:Wait()
	probe("GetPlayerFromCharacter", function() assert(Players:GetPlayerFromCharacter(char) == p, "returns nil") end)
	probe("Raycast", function() return workspace:Raycast(Vector3.new(0, 5, 0), Vector3.new(0, -10, 0), RaycastParams.new()) end)
	probe("Overlap", function() return workspace:GetPartBoundsInRadius(Vector3.zero, 5) end)
	probe("Filter", function() return TextService:FilterStringAsync("a", 1):GetNonChatStringForBroadcastAsync() end)
	probe("DistanceFromCharacter", function() return p:DistanceFromCharacter(Vector3.zero) end)
	probe("PartDefaults", function() local x = Instance.new("Part") return x.Size, x.Position, x.CFrame, x.Anchored, x.Transparency end)
	probe("CFrameSync", function() local x = Instance.new("Part") x.CFrame = CFrame.new(1, 2, 3) assert(x.Position == Vector3.new(1, 2, 3), "Position stale") end)
	probe("PartPivot", function() local x = Instance.new("Part") x:PivotTo(CFrame.new(1, 2, 3)) return x:GetPivot() end)
	probe("LoadAnimation", function() local a = Instance.new("Animator") return a:LoadAnimation(Instance.new("Animation")) end)
	probe("Sound", function() Instance.new("Sound"):Play() end)
	probe("Ban", function() Players:BanAsync({ UserIds = { 5 }, Duration = 1, DisplayReason = "", PrivateReason = "" }) end)
	probe("QueryDescendants", function() return workspace:QueryDescendants("Part") end)
	probe("ToolActivated", function() return Instance.new("Tool").Activated:Connect(function() end) end)
	probe("Prompt", function() return Instance.new("ProximityPrompt").Triggered:Connect(function() end) end)
	probe("NetworkPing", function() return p:GetNetworkPing() end)
	probe("GetProductInfoAsync", function() return game:GetService("MarketplaceService"):GetProductInfoAsync(1) end)
	probe("osdate", function() return os.date("!*t").yday end)
	probe("HumanoidRootLook", function() return char.HumanoidRootPart.CFrame.LookVector, char.HumanoidRootPart.AssemblyLinearVelocity end)
	probe("TagsNewProxy", function() return Random.new(5):NextUnitVector() end)
	probe("Attr NaN", function() workspace:SetAttribute("a", { 1 }) error("SetAttribute accepts a table", 0) end)
	probe("FFC", function() workspace:FindFirstChild(nil) error("FindFirstChild(nil) does not error", 0) end)
end)
remote("Ping").OnServerEvent:Connect(function() end)

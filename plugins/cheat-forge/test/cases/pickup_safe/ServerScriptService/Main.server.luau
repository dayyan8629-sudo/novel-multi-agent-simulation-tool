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
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 0 }) end)
local coins = Instance.new("Folder") coins.Name = "Coins" coins.Parent = workspace
for i = 1, 5 do
	local c = Instance.new("Part") c.Name = "Coin" c.Size = Vector3.new(2, 2, 2) c.Position = Vector3.new(i * 2, 5, 0) c.Anchored = true c.Parent = coins
end
local last = {}
remote("Collect").OnServerEvent:Connect(function(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or os.clock() - (last[player] or 0) < 0.5 then return end
	last[player] = os.clock()
	for _, c in coins:GetChildren() do
		if (c.Position - root.Position).Magnitude < 12 then c:Destroy() player.leaderstats.Coins.Value += 1 return end
	end
end)

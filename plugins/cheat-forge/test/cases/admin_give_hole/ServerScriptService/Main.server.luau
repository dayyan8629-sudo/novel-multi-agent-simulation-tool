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
remote("AdminCommand").OnServerEvent:Connect(function(player, cmd, targetName, amount)
	-- TODO: check admin
	local target = Players:FindFirstChild(targetName)
	if not target then return end
	if cmd == "give" then target.leaderstats.Coins.Value += tonumber(amount) or 0
	end
end)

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
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 100, Potions = 0 }) end)
remote("AdminGive").OnServerEvent:Connect(function(player, amount)
	if player.UserId ~= game.CreatorId then return end
	player.leaderstats.Coins.Value += amount
end)
remote("AdminKick").OnServerEvent:Connect(function(player, name)
	if player.UserId ~= game.CreatorId then return end
	local t = Players:FindFirstChild(tostring(name)) if t then t:Kick() end
end)

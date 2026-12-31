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
local Data = require(script.Parent.PlayerData)
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 0 }) Data[p] = { Ore = 25 } end)
Players.PlayerRemoving:Connect(function(p) Data[p] = nil end)
remote("SellOre").OnServerEvent:Connect(function(player, amount)
	if type(amount) ~= "number" or amount < 1 or amount % 1 ~= 0 then return end
	local d = Data[player]
	if not d or d.Ore < amount then return end
	d.Ore -= amount
	player.leaderstats.Coins.Value += amount * 3
end)

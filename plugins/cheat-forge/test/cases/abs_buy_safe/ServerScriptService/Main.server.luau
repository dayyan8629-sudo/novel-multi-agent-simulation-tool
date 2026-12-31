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
remote("BuyPotion").OnServerEvent:Connect(function(player, n)
	if type(n) ~= "number" or n ~= n or math.abs(n) > 1000 then return end
	n = math.floor(math.abs(n))
	local cost = n * 5
	if player.leaderstats.Coins.Value < cost then return end
	player.leaderstats.Coins.Value -= cost
	player.leaderstats.Potions.Value += n
end)

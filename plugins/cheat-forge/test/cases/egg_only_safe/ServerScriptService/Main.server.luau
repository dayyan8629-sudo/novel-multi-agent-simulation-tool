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
local rng = Random.new()
local EGGS = { Basic = { Price = 50 } }
remote("Hatch").OnServerEvent:Connect(function(player, name)
	local egg = EGGS[name]
	if not egg or player.leaderstats.Coins.Value < egg.Price then return end
	player.leaderstats.Coins.Value -= egg.Price
	local pet = if rng:NextInteger(1, 100) <= 5 then "Dragon" elseif rng:NextInteger(1, 100) < 40 then "Dog" else "Cat"
	local v = Instance.new("StringValue") v.Name = pet v.Value = pet
	v.Parent = player
end)

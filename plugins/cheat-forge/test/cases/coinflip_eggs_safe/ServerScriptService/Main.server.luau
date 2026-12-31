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
local rng = Random.new()
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 100 }) local f = Instance.new("Folder") f.Name = "Pets" f.Parent = p end)
remote("CoinFlip").OnServerEvent:Connect(function(player, bet)
	if type(bet) ~= "number" or bet % 1 ~= 0 or bet < 1 or bet > 1000 then return end
	local coins = player.leaderstats.Coins
	if coins.Value < bet then return end
	coins.Value -= bet
	if rng:NextNumber() < 0.45 then coins.Value += bet * 2 end
end)
local EGGS = { Basic = { Price = 50, Pets = { { "Cat", 70 }, { "Dog", 25 }, { "Dragon", 5 } } } }
local function hatch(player, eggName)
	local egg = EGGS[eggName]
	if not egg or player.leaderstats.Coins.Value < egg.Price then return false, "Not enough coins" end
	player.leaderstats.Coins.Value -= egg.Price
	local roll = rng:NextInteger(1, 100)
	for _, e in egg.Pets do
		roll -= e[2]
		if roll <= 0 then
			local pet = Instance.new("StringValue") pet.Name = e[1] pet.Value = e[1] pet.Parent = player.Pets
			return true, e[1]
		end
	end
end
remote("Hatch", "RemoteFunction").OnServerInvoke = hatch

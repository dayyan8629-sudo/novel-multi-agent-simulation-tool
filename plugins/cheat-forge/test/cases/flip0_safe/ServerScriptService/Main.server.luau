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
remote("CoinFlip").OnServerEvent:Connect(function(player, bet)
	if type(bet) ~= "number" or bet % 1 ~= 0 or bet < 1 or bet > 1000 then return end
	local coins = player.leaderstats.Coins
	if coins.Value < bet then return end
	coins.Value -= bet
	if rng:NextNumber() < 0.3 then coins.Value += bet * 2 end
end)

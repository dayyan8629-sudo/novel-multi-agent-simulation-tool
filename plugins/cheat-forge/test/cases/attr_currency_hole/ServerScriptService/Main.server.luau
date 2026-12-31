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
Players.PlayerAdded:Connect(function(p) p:SetAttribute("Coins", 50) end)
remote("BuyBoost").OnServerEvent:Connect(function(player, price)
	if type(price) ~= "number" or price < 0 or price ~= price then return end
	if player:GetAttribute("Coins") < price then return end
	player:SetAttribute("Coins", player:GetAttribute("Coins") - price)
	player:SetAttribute("Boosts", (player:GetAttribute("Boosts") or 0) + 1)
end)
remote("BuyGun").OnServerEvent:Connect(function(player)
	if player:GetAttribute("Coins") < 500 then return end
	player:SetAttribute("Gun", true) -- hole: forgets to take the coins
end)

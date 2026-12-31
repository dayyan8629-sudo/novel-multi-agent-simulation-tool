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
local Config = require(script.Parent.Config)
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 100, Wood = 0 }) end)
remote("Shop").OnServerEvent:Connect(function(player: Player, action, data)
	if type(action) ~= "string" or type(data) ~= "table" then return end
	local ls = player.leaderstats
	if action == "Buy" then
		local item, qty = Config.Items[data.Item], data.Quantity
		if not item or type(qty) ~= "number" or qty < 1 or qty % 1 ~= 0 or qty > 99 then return end
		local cost = item.Price * qty
		if ls.Coins.Value < cost then return end
		ls.Coins.Value -= cost
		ls.Wood.Value += qty
	elseif action == "Sell" then
		local n = ls.Wood.Value
		ls.Wood.Value = 0
		ls.Coins.Value += n * 2
	end
end)

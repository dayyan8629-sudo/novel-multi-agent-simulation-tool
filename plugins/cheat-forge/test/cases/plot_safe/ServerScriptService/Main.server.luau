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
Players.PlayerAdded:Connect(function(p)
	stats(p, { Cash = 500, Furniture = 0 })
	local plot = Instance.new("Folder") plot.Name = p.Name .. "Plot" plot.Parent = workspace
end)
local PRICES = { Chair = 50, Table = 120 }
remote("PlaceItem").OnServerEvent:Connect(function(player, name, cf)
	if type(name) ~= "string" or typeof(cf) ~= "CFrame" then return end
	local price = PRICES[name]
	if not price then return end
	if cf.Position.Magnitude > 100 or player.leaderstats.Cash.Value < price then return end
	player.leaderstats.Cash.Value -= price
	local part = Instance.new("Part") part.Name = name part.CFrame = cf part.Anchored = true
	part.Parent = workspace[player.Name .. "Plot"]
	player.leaderstats.Furniture.Value += 1
end)

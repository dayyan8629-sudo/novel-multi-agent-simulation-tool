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
local Handlers = {}
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 0 }) end)
function Handlers.AddCoins(player, amount) player.leaderstats.Coins.Value += amount end
remote("Network").OnServerEvent:Connect(function(player, ...)
	local args = { ... }
	local h = Handlers[args[1]]
	if h then h(player, table.unpack(args, 2)) end
end)

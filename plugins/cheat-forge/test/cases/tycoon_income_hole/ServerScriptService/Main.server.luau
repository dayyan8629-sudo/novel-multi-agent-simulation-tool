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
	stats(p, { Cash = 0 })
	while p.Parent do task.wait(1) p.leaderstats.Cash.Value += 5 end
end)
remote("AddCash").OnServerEvent:Connect(function(player, amount) player.leaderstats.Cash.Value += amount end)

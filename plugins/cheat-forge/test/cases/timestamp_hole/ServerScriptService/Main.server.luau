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
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 0 }) end)
remote("QuestDone").OnServerEvent:Connect(function(player, reward)
	if type(reward) ~= "number" or reward ~= reward or reward < 0 or reward > 1e6 then return end
	player:SetAttribute("LastQuest", os.time())
	player.leaderstats.Coins.Value += reward
end)
remote("Daily").OnServerEvent:Connect(function(player)
	-- hole: never compares with LastDaily
	player:SetAttribute("LastDaily", os.time())
	player.leaderstats.Coins.Value += 500
end)

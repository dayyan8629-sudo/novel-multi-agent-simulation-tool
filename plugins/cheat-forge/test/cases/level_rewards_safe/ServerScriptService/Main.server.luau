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
Players.PlayerAdded:Connect(function(p) stats(p, { Level = 1, Gems = 0 }) end)
local claimed = {}
remote("ClaimLevelReward").OnServerEvent:Connect(function(player, level)
	if type(level) ~= "number" or level % 1 ~= 0 or level < 1 or level > 50 then return end
	if player.leaderstats.Level.Value < level then return end
	claimed[player] = claimed[player] or {}
	if claimed[player][level] then return end
	claimed[player][level] = true
	player.leaderstats.Gems.Value += level * 10
end)

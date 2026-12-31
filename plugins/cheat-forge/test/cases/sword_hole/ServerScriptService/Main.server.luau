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
	stats(p, { Kills = 0 })
	p.CharacterAdded:Connect(function(char)
		task.wait(0.1)
		local sword = Instance.new("Tool") sword.Name = "Sword" sword.Parent = p.Backpack
		sword.Activated:Connect(function() end)
	end)
end)
local last = {}
remote("SwordHit").OnServerEvent:Connect(function(player, hitPart, damage)
	if typeof(hitPart) ~= "Instance" or not hitPart:IsA("BasePart") then return end
	local victim = Players:GetPlayerFromCharacter(hitPart.Parent)
	if not victim or victim == player then return end
	
	victim.Character.Humanoid:TakeDamage(damage)
end)

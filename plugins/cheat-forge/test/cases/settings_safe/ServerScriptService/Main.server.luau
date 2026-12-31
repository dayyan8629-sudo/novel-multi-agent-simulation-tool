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
	stats(p, { Coins = 0 })
	p:SetAttribute("MusicVolume", 0)
	p:SetAttribute("EquippedSlot", 1)
	p:SetAttribute("PetName", "Dog")
end)
remote("SetVolume").OnServerEvent:Connect(function(player, v)
	if type(v) ~= "number" or v ~= v then return end
	player:SetAttribute("MusicVolume", math.clamp(v, 0, 10))
end)
remote("EquipSlot").OnServerEvent:Connect(function(player, slot)
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > 9 then return end
	player:SetAttribute("EquippedSlot", slot)
end)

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
_G.Data = {}
Players.PlayerAdded:Connect(function(p)
	stats(p, { Coins = 1000 })
	_G.Data[p.UserId] = { Pets = { Dog = true }, Slots = 1 }
	local e = Instance.new("StringValue") e.Name = "Equipped" e.Parent = p
end)
local busy = {}
remote("EquipPet").OnServerEvent:Connect(function(player, pet)
	if type(pet) ~= "string" or busy[player] then return end
	busy[player] = true
	if _G.Data[player.UserId].Pets[pet] then player.Equipped.Value = pet end
	task.wait(0.5)
	busy[player] = nil
end)

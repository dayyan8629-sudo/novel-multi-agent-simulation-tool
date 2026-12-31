-- The save script many first games have. It looks fine in Studio.
local Players = game:GetService("Players")
local store = game:GetService("DataStoreService"):GetDataStore("PlayerData")

Players.PlayerAdded:Connect(function(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats

	local data
	pcall(function()
		data = store:GetAsync(player.UserId)
	end)
	coins.Value = data or 0
end)

Players.PlayerRemoving:Connect(function(player)
	store:SetAsync(player.UserId, player.leaderstats.Coins.Value)
end)

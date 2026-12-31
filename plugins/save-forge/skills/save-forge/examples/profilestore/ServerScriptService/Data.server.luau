-- ProfileStore (https://github.com/MadStudioRoblox/ProfileStore), used as its guide
-- shows. To run this example, put ProfileStore.luau from there in ServerStorage.
local Players = game:GetService("Players")
local Marketplace = game:GetService("MarketplaceService")
local ProfileStore = require(game.ServerStorage.ProfileStore)

local PlayerStore = ProfileStore.New("PlayerStore", { Coins = 0, Receipts = {} })
local Profiles = {}
local Data = {}

local function added(player)
	local profile = PlayerStore:StartSessionAsync(`{player.UserId}`, {
		Cancel = function() return player.Parent ~= Players end,
	})
	if not profile then
		player:Kick("Profile load fail - please rejoin")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		Profiles[player] = nil
		player:Kick("Profile session end - please rejoin")
	end)
	if player.Parent == Players then Profiles[player] = profile else profile:EndSession() end
end

for _, player in Players:GetPlayers() do task.spawn(added, player) end
Players.PlayerAdded:Connect(added)
Players.PlayerRemoving:Connect(function(player)
	local profile = Profiles[player]
	if profile then profile:EndSession() end
end)

-- Give the coins, then wait until they are really saved before telling Roblox.
Marketplace.ProcessReceipt = function(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local profile = player and Profiles[player]
	if not profile then return Enum.ProductPurchaseDecision.NotProcessedYet end
	local receipts = profile.Data.Receipts
	if not table.find(receipts, info.PurchaseId) then
		table.insert(receipts, info.PurchaseId)
		if #receipts > 100 then table.remove(receipts, 1) end
		profile.Data.Coins += 500
	end
	local saved = table.find(profile.LastSavedData.Receipts, info.PurchaseId) ~= nil
	if not saved then
		local done = profile.OnAfterSave:Connect(function(last) saved = saved or table.find(last.Receipts, info.PurchaseId) ~= nil end)
		profile:Save()
		while not saved and profile:IsActive() do task.wait(0.1) end
		done:Disconnect()
	end
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

_G.Profiles = Profiles

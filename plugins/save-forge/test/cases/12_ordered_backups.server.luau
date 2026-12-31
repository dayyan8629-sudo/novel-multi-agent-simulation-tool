-- A careful tutorial script: pcall, retries, autosave, BindToClose, kick on failure.
-- It has no session locking.
local Players = game:GetService("Players")
local store = game:GetService("DataStoreService"):GetDataStore("PlayerData")
local loaded = {}
local DSS = game:GetService("DataStoreService")

local function try(fn)
	for i = 1, 5 do
		local ok, res = pcall(fn)
		if ok then return true, res end
		task.wait(i)
	end
	return false
end

local function save(player)
	if not loaded[player] then return end
	local coins = player.leaderstats.Coins.Value
	try(function() local n = os.time()
		DSS:GetDataStore("d", player.UserId):SetAsync(n, { Coins = coins })
		DSS:GetOrderedDataStore("o", player.UserId):SetAsync(n, n) end)
end

local function added(player)
	local ok, data = try(function() local top = DSS:GetOrderedDataStore("o", player.UserId):GetSortedAsync(false, 1):GetCurrentPage()[1]
		return top and DSS:GetDataStore("d", player.UserId):GetAsync(top.value) end)
	if not player.Parent then return end
	if not ok then player:Kick("Your data could not be loaded. Please rejoin.") return end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data and data.Coins or 0
	coins.Parent = folder
	folder.Parent = player
	loaded[player] = true
end

Players.PlayerAdded:Connect(added)
Players.PlayerRemoving:Connect(function(player)
	save(player)
	loaded[player] = nil
end)

game:BindToClose(function()
	local left = 0
	for _, player in Players:GetPlayers() do
		left += 1
		task.spawn(function() save(player) left -= 1 end)
	end
	while left > 0 do task.wait() end
	task.wait(2)
end)

while true do
	task.wait(180)
	for _, player in Players:GetPlayers() do task.spawn(save, player) end
end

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
Players.PlayerAdded:Connect(function(p) stats(p, { Coins = 0 }) p:SetAttribute("LastDaily", 0) end)
local CODES = { RELEASE = 500, SORRY100 = 100 }
local used = {}
remote("ClaimDaily").OnServerEvent:Connect(function(player)
	if os.time() - player:GetAttribute("LastDaily") < 86400 then return end
	player:SetAttribute("LastDaily", os.time())
	player.leaderstats.Coins.Value += 250
end)
remote("Redeem", "RemoteFunction").OnServerInvoke = function(player, code)
	if type(code) ~= "string" then return "Invalid" end
	code = code:upper():gsub("%s", "")
	local r = CODES[code]
	if not r then return "Invalid" end
	used[player.UserId] = used[player.UserId] or {}
	if used[player.UserId][code] then return "Used" end
	used[player.UserId][code] = true
	player.leaderstats.Coins.Value += r
	return "OK"
end

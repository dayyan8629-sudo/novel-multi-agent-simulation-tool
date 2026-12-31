local Data = require(script.Parent.Data)
local Codes = { LAUNCH = 500 }
local rs = game:GetService("ReplicatedStorage")
local redeem = Instance.new("RemoteFunction", rs)
redeem.Name = "Redeem"
local sell = Instance.new("RemoteEvent", rs)
sell.Name = "Sell"
game.Players.PlayerAdded:Connect(function(p) Data.players[p] = { Gems = 0, Items = { Rock = 3 } } end)
-- forgets to remember that a code was used
redeem.OnServerInvoke = function(player, code)
	local gems = Codes[code]
	if gems then Data.get(player).Gems += gems return true end
	return false
end
-- correct
sell.OnServerEvent:Connect(function(player, item)
	local d = Data.get(player)
	if type(item) ~= "string" or (d.Items[item] or 0) < 1 then return end
	d.Items[item] -= 1
	d.Gems += 5
end)

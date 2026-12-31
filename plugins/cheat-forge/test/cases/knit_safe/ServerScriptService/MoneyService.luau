local Players = game:GetService("Players")
local Knit = require(script.Parent.Knit)
local MoneyService = Knit.CreateService({ Name = "MoneyService", Client = {} })
local UPGRADES = { Speed = { Base = 100, Mult = 1.5 }, Power = { Base = 200, Mult = 2 } }
function MoneyService.Client:BuyUpgrade(player, name)
	return self.Server:BuyUpgrade(player, name)
end
function MoneyService:BuyUpgrade(player, name)
	local u = UPGRADES[name]
	if not u then return false end
	local lvl = player:GetAttribute(name) or 0
	local cost = math.floor(u.Base * u.Mult ^ lvl)
	if player:GetAttribute("Money") < cost then return false end
	player:SetAttribute("Money", player:GetAttribute("Money") - cost)
	player:SetAttribute(name, lvl + 1)
	return true
end
function MoneyService.Client:Donate(player, target, amount)
	if typeof(target) ~= "Instance" or not target:IsA("Player") or target == player then return end
	if type(amount) ~= "number" or amount < 1 or amount % 1 ~= 0 then return end
	if player:GetAttribute("Money") < amount then return end
	player:SetAttribute("Money", player:GetAttribute("Money") - amount)
	target:SetAttribute("Money", target:GetAttribute("Money") + amount)
end
function MoneyService:KnitStart()
	local function add(p) p:SetAttribute("Money", 1000) end
	Players.PlayerAdded:Connect(add)
	for _, p in Players:GetPlayers() do add(p) end
end
return MoneyService

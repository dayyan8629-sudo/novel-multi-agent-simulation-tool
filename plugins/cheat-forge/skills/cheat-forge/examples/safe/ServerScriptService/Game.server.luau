-- The same kind of game, with the checks in place.
local Players = game:GetService("Players")
local Remotes = Instance.new("Folder")
Remotes.Name = "Remotes"
Remotes.Parent = game.ReplicatedStorage

local PRICES = { Sword = 100, Shield = 250 }
local POTION_PRICE = 50
local last = {}

local function remote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = Remotes
	return r
end
local BuyPotion, BuyItem, Click, Attack = remote("BuyPotion"), remote("BuyItem"), remote("Click"), remote("Attack")

local function ready(player, what, seconds)
	local key = player.UserId .. what
	if os.clock() - (last[key] or -100) < seconds then return false end
	last[key] = os.clock()
	return true
end
local function whole(n, max)
	return type(n) == "number" and n == n and n % 1 == 0 and n >= 1 and n <= max
end

Players.PlayerAdded:Connect(function(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Coins", "Potions" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player
end)

BuyPotion.OnServerEvent:Connect(function(player, amount)
	if not whole(amount, 100) then return end
	local s = player.leaderstats
	local cost = amount * POTION_PRICE
	if s.Coins.Value < cost then return end
	s.Coins.Value -= cost
	s.Potions.Value += amount
end)

BuyItem.OnServerEvent:Connect(function(player, name)
	local price = type(name) == "string" and PRICES[name]
	if not price or player.leaderstats.Coins.Value < price then return end
	player.leaderstats.Coins.Value -= price
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.Parent = player.Backpack
end)

Click.OnServerEvent:Connect(function(player)
	if ready(player, "click", 0.2) then player.leaderstats.Coins.Value += 1 end
end)

Attack.OnServerEvent:Connect(function(player, target)
	if typeof(target) ~= "Instance" or not target:IsA("Player") or target == player then return end
	if not ready(player, "attack", 0.5) then return end
	local a, b = player.Character and player.Character:FindFirstChild("HumanoidRootPart"), target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if a and b and (a.Position - b.Position).Magnitude < 8 then target.Character.Humanoid:TakeDamage(25) end
end)

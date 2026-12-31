-- Every remote here can be abused. They are all common mistakes.
local Players = game:GetService("Players")
local Remotes = Instance.new("Folder")
Remotes.Name = "Remotes"
Remotes.Parent = game.ReplicatedStorage

local function remote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = Remotes
	return r
end
local BuyPotion, BuySword, Reward, Click, Gift, Remove, Crates, Attack = remote("BuyPotion"), remote("BuySword"), remote("Reward"), remote("Click"), remote("Gift"), remote("Remove"), remote("Crates"), remote("Attack")

Players.PlayerAdded:Connect(function(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Coins", "Potions", "Crates" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player
end)

-- a negative amount pays the player
BuyPotion.OnServerEvent:Connect(function(player, amount)
	local s = player.leaderstats
	local cost = amount * 50
	if s.Coins.Value >= cost then
		s.Coins.Value -= cost
		s.Potions.Value += amount
	end
end)

-- the client sends the price
BuySword.OnServerEvent:Connect(function(player, name, price)
	if name ~= "Sword" then return end
	if player.leaderstats.Coins.Value < price then return end
	player.leaderstats.Coins.Value -= price
	local sword = Instance.new("Tool")
	sword.Name = "Sword"
	sword.Parent = player.Backpack
end)

-- the client says how much it earned
Reward.OnServerEvent:Connect(function(player, coins)
	if typeof(coins) == "number" and coins > 0 and coins < 1e7 then player.leaderstats.Coins.Value += coins end
end)

-- no cooldown
Click.OnServerEvent:Connect(function(player)
	player.leaderstats.Coins.Value += 1
end)

-- takes from whoever the client names
Gift.OnServerEvent:Connect(function(player, from, amount)
	if typeof(from) ~= "Instance" or type(amount) ~= "number" or amount < 1 or amount > 100 then return end
	if not from:FindFirstChild("leaderstats") then return end
	from.leaderstats.Coins.Value -= amount
	player.leaderstats.Coins.Value += amount
end)

-- deletes whatever it is given
Remove.OnServerEvent:Connect(function(player, thing)
	if typeof(thing) == "Instance" then thing:Destroy() end
end)

-- loops as often as the client says
Crates.OnServerEvent:Connect(function(player, count)
	if type(count) ~= "number" then return end
	local opened = 0
	for i = 1, count do opened += 1 end
end)

-- any distance, any time
Attack.OnServerEvent:Connect(function(player, target)
	if typeof(target) == "Instance" and target:IsA("Player") and target ~= player and target.Character then
		target.Character.Humanoid:TakeDamage(25)
	end
end)

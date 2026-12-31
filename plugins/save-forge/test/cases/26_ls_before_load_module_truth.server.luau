--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local store = game:GetService("DataStoreService"):GetDataStore("Main_v1")
type Data = { Coins: number, Lock: { Job: string, At: number }? }
local cache: { [Player]: Data } = {}
local EXPIRE = 600
local function keyOf(p: Player): string return "u_" .. p.UserId end
local function load(p: Player): Data?
	for i = 1, 60 do
		local mine = false
		local ok, res = pcall(function()
			return store:UpdateAsync(keyOf(p), function(old)
				local d = old or { Coins = 0 }
				if d.Lock and d.Lock.Job ~= game.JobId and os.time() - d.Lock.At < EXPIRE then mine = false return nil end
				d.Lock = { Job = game.JobId, At = os.time() }
				mine = true
				return d
			end)
		end)
		if ok and mine then return res end
		task.wait(5)
		if not p.Parent then return nil end
	end
	return nil
end
local function save(p: Player, release: boolean)
	local d = cache[p]
	if not d then return end
	for i = 1, 6 do
		local ok = pcall(function()
			store:UpdateAsync(keyOf(p), function(old)
				if old and old.Lock and old.Lock.Job ~= game.JobId then return nil end
				local out = table.clone(d)
				out.Lock = if release then nil else { Job = game.JobId, At = os.time() }
				return out
			end)
		end)
		if ok then return end
		task.wait(i)
	end
end
local function release(p) if cache[p] then save(p, true) cache[p] = nil end end
local function added(p: Player)
	local pre = Instance.new("Folder") pre.Name = "leaderstats" pre.Parent = p local cc = Instance.new("IntValue", pre) cc.Name = "Coins"
	local d = load(p)
	if not d then p:Kick("Data did not load") return end
	cache[p] = d
	if not p.Parent then release(p) return end
	local ls = Instance.new("Folder") ls.Name = "leaderstats"
	local c = Instance.new("IntValue", ls) c.Name = "Coins" c.Value = d.Coins
	c.Changed:Connect(function(v) d.Coins = v end)
	ls:Destroy() cc.Value = d.Coins cc.Changed:Connect(function(v) d.Coins = v end)
	--POST
end
Players.PlayerAdded:Connect(added)
for _, p in Players:GetPlayers() do task.spawn(added, p) end
Players.PlayerRemoving:Connect(release)
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 180 then return end
	acc = 0
	for p in cache do task.spawn(save, p, false) end
end)
game:BindToClose(function()
	for p in cache do task.spawn(release, p) end
	while next(cache) do task.wait() end
end)

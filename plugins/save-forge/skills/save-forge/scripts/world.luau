-- A small pretend Roblox: several servers share one DataStore and one clock.
-- The clock is virtual, so an hour of play takes a moment.
local luau = require("@lune/luau")
local net = require("@lune/net")
local rbx = require("@lune/roblox")
local serde = require("@lune/serde")

local EPOCH = 1_800_000_000
local World = {}
World.__index = World

function World.new()
	return setmetatable({
		now = 0, seq = 0, heap = {}, stores = {}, servers = {}, topics = {}, memory = {}, guid = 0,
		latency = 0.15, faults = {}, log = {}, unsupported = {}, errors = {}, requests = {}, version = 0,
	}, World)
end

function World:note(server, text)
	table.insert(self.log, { at = self.now, server = server and server.name or "", text = text })
end

----------------------------------------------------------------- the clock
function World:at(time, fn)
	self.seq += 1
	local h, item = self.heap, { time, self.seq, fn }
	local i = #h + 1
	h[i] = item
	while i > 1 do
		local p = i // 2
		if h[p][1] < item[1] or (h[p][1] == item[1] and h[p][2] < item[2]) then break end
		h[i], h[p] = h[p], item
		i = p
	end
	return item
end

function World:pop()
	local h = self.heap
	local top, last = h[1], table.remove(h)
	local n = #h
	if n > 0 then
		local i = 1
		while true do
			local c = i * 2
			if c > n then break end
			if c < n and (h[c + 1][1] < h[c][1] or (h[c + 1][1] == h[c][1] and h[c + 1][2] < h[c][2])) then c += 1 end
			if last[1] < h[c][1] or (last[1] == h[c][1] and last[2] < h[c][2]) then break end
			h[i] = h[c]
			i = c
		end
		h[i] = last
	end
	return top
end

-- Let time pass, or stop early once `done()` is true.
function World:run(seconds, done)
	local stop = self.now + seconds
	while self.heap[1] and self.heap[1][1] <= stop do
		if done and done() then return true end
		local item = self:pop()
		self.now = math.max(self.now, item[1])
		item[3]()
	end
	if done and done() then return true end
	self.now = stop
	return false
end

----------------------------------------------------------------- pretend Instances
local Signal = {}
Signal.__index = Signal
-- Lune's error text has a stack of our own files under it; keep the first line.
local function tidy(err)
	local line = tostring(err):split("\n")[1]
	return (line:gsub("^runtime error: ", ""):gsub('%[string "(.-)"%]', "%1"))
end
World.tidy = tidy

local function newSignal(server)
	return setmetatable({ server = server, list = {} }, Signal)
end
function Signal:Connect(fn)
	local c = { fn = fn, Connected = true }
	local list = self.list
	table.insert(list, c)
	function c.Disconnect()
		c.Connected = false
		local i = table.find(list, c)
		if i then table.remove(list, i) end
	end
	c.disconnect = c.Disconnect
	return c
end
Signal.connect = Signal.Connect
Signal.ConnectParallel = Signal.Connect
function Signal:Once(fn)
	local c
	c = self:Connect(function(...) c.Disconnect() fn(...) end)
	return c
end
function Signal:Wait()
	local co = coroutine.running()
	self:Once(function(...) self.server:resume(co, ...) end)
	return coroutine.yield()
end
function Signal:fire(...)
	for _, c in table.clone(self.list) do
		if c.Connected then self.server:spawn(c.fn, ...) end
	end
end

local EVENTS = {}
for name in ([[Changed ChildAdded ChildRemoved DescendantAdded DescendantRemoving AncestryChanged AttributeChanged Destroying
PlayerAdded PlayerRemoving Heartbeat Stepped PreSimulation PostSimulation OnServerEvent Event CharacterAdded CharacterRemoving
CharacterAppearanceLoaded Chatted Idled Touched TouchEnded Triggered MouseClick Died PromptGamePassPurchaseFinished
PromptProductPurchaseFinished PromptPurchaseFinished MessageOut Close Activated Deactivated Equipped Unequipped]]):gmatch("%S+") do EVENTS[name] = true end

local VALUES = { IntValue = 0, NumberValue = 0, StringValue = "", BoolValue = false }
local META = setmetatable({}, { __mode = "k" })
local Methods, ClassMethods = {}, {}

local function isA(class: string, want: string): boolean
	if class == want or want == "Instance" then return true end
	if want == "LuaSourceContainer" then return class:find("Script") ~= nil end
	if want == "BaseScript" then return class == "Script" or class == "LocalScript" end
	if want == "BasePart" then return class == "Part" or class == "MeshPart" or class == "UnionOperation" or class == "WedgePart" end
	if want == "PVInstance" then return class == "Model" or isA(class, "BasePart") end
	if want == "ValueBase" then return class:sub(-5) == "Value" end
	return false
end

local function fullName(inst)
	local parts, at = {}, inst
	while at and META[at].class ~= "DataModel" do
		table.insert(parts, 1, META[at].props.Name)
		at = META[at].parent
	end
	return table.concat(parts, ".")
end

local instMeta = {}
local function newInstance(server, class, name)
	local self = setmetatable({}, instMeta)
	META[self] = { server = server, class = class, children = {}, attrs = {}, signals = {}, parent = nil,
		props = { Name = name or class, ClassName = class, Archivable = true, Value = VALUES[class], Enabled = if class:find("Script") then true else nil } }
	if isA(class, "BasePart") then
		local p = META[self].props
		p.Size, p.Position, p.CFrame, p.Anchored, p.CanCollide, p.Transparency = rbx.Vector3.new(4, 1.2, 2), rbx.Vector3.zero, rbx.CFrame.new(), false, true, 0
		p.AssemblyLinearVelocity = rbx.Vector3.zero
	end
	return self
end
local function signalOf(inst, key)
	local m = META[inst]
	m.signals[key] = m.signals[key] or newSignal(m.server)
	return m.signals[key]
end
local function fire(inst, key, ...)
	local s = META[inst].signals[key]
	if s then s:fire(...) end
end
local function setParent(inst, parent)
	local m = META[inst]
	if m.parent == parent then return end
	if m.locked and parent then error("The Parent property of " .. m.props.Name .. " is locked", 3) end
	local old = m.parent
	if old then
		local kids = META[old].children
		table.remove(kids, table.find(kids, inst))
		fire(old, "ChildRemoved", inst)
	end
	m.parent = parent
	if parent then
		table.insert(META[parent].children, inst)
		fire(parent, "ChildAdded", inst)
	end
	fire(inst, "AncestryChanged", inst, parent)
end

-- Classes whose settable properties are all known: anything else is a mistake.
local STRICT = { Folder = {}, IntValue = {}, NumberValue = {}, StringValue = {}, BoolValue = {}, Configuration = {},
	Player = { Character = true, Team = true, TeamColor = true, Neutral = true, RespawnLocation = true, ReplicationFocus = true, CameraMode = true, CameraMaxZoomDistance = true, CameraMinZoomDistance = true, CanLoadCharacterAppearance = true, CharacterAppearanceId = true, DevEnableMouseLock = true, DevComputerMovementMode = true, DevTouchMovementMode = true, DevComputerCameraMode = true, DevTouchCameraMode = true, HealthDisplayDistance = true, NameDisplayDistance = true, AutoJumpEnabled = true } }

instMeta.__type = "Instance"
instMeta.__tostring = function(self) return META[self].props.Name end
instMeta.__index = function(self, key)
	local m = META[self]
	if key == "Parent" then return m.parent end
	local v = m.props[key]
	if v ~= nil then return v end
	local class = ClassMethods[m.class]
	if class and class[key] ~= nil then return class[key] end
	if Methods[key] then return Methods[key] end
	for _, c in m.children do
		if META[c].props.Name == key then return c end
	end
	if EVENTS[key] then return signalOf(self, key) end
	if m.class == "ObjectValue" and key == "Value" then return nil end
	if m.nilable and m.nilable[key] then return nil end
	if m.class ~= "Folder" and not m.class:find("Script") and not VALUES[m.class] then
		-- Could be a real Roblox feature that is not pretended here.
		m.server.world.unsupported[m.class .. "." .. tostring(key)] = true
	end
	error(`{key} is not a valid member of {m.class} "{fullName(self)}"`, 2)
end
instMeta.__newindex = function(self, key, value)
	local m = META[self]
	if key == "Parent" then return setParent(self, value) end
	if key == "Value" and VALUES[m.class] ~= nil then
		if type(VALUES[m.class]) == "number" and type(value) == "string" then value = tonumber(value) or value end
		if typeof(value) ~= typeof(VALUES[m.class]) then error(`invalid argument #3 ({typeof(VALUES[m.class])} expected, got {typeof(value)})`, 2) end
		if m.class == "IntValue" then value = if value ~= value then 0 else math.round(value) end
	end
	if m.props[key] == nil and STRICT[m.class] and not STRICT[m.class][key] then error(`{key} is not a valid member of {m.class} "{fullName(self)}"`, 2) end
	if m.props[key] == value then return end
	m.props[key] = value
	if key == "CFrame" then m.props.Position = value.Position
	elseif key == "Position" and m.props.CFrame then m.props.CFrame = m.props.CFrame - m.props.CFrame.Position + value end
	if m.props.Value ~= nil and VALUES[m.class] ~= nil then
		if key == "Value" then fire(self, "Changed", value) end
	else
		fire(self, "Changed", key)
	end
	fire(self, "prop:" .. tostring(key))
end

function Methods:IsA(class) return isA(META[self].class, class) end
function Methods:GetFullName() return fullName(self) end
function Methods:GetChildren() return table.clone(META[self].children) end
function Methods:GetDescendants()
	local out = {}
	local function go(i) for _, c in META[i].children do table.insert(out, c) go(c) end end
	go(self)
	return out
end
function Methods:FindFirstChild(name, deep)
	if name == nil then error("Argument 1 missing or nil", 2) end
	for _, c in if deep then self:GetDescendants() else META[self].children do
		if META[c].props.Name == name then return c end
	end
	return nil
end
function Methods:FindFirstChildOfClass(class)
	for _, c in META[self].children do if META[c].class == class then return c end end
	return nil
end
function Methods:FindFirstChildWhichIsA(class)
	for _, c in META[self].children do if c:IsA(class) then return c end end
	return nil
end
function Methods:FindFirstAncestor(name)
	local at = META[self].parent
	while at do if META[at].props.Name == name then return at end at = META[at].parent end
	return nil
end
function Methods:IsDescendantOf(other)
	local at = META[self].parent
	while at do if at == other then return true end at = META[at].parent end
	return false
end
function Methods:IsAncestorOf(other) return other:IsDescendantOf(self) end
function Methods:WaitForChild(name, timeout)
	local server = META[self].server
	local waited = 0
	while true do
		local c = self:FindFirstChild(name)
		if c then return c end
		if timeout and waited >= timeout then return nil end
		if not timeout and waited > 5 and waited < 5.11 then
			table.insert(server.world.errors, `{server.name}: Infinite yield possible on '{fullName(self)}:WaitForChild("{name}")'`)
		end
		waited += server:sleep(0.1)
	end
end
function Methods:Destroy()
	local server = META[self].server
	if server.onDestroy then server.onDestroy(self) end
	setParent(self, nil)
	fire(self, "Destroying")
	META[self].locked = true
	for _, c in self:GetChildren() do c:Destroy() end
end
Methods.Remove = function(self) setParent(self, nil) end
function Methods:ClearAllChildren() for _, c in self:GetChildren() do c:Destroy() end end
function Methods:Clone()
	local m = META[self]
	local copy = newInstance(m.server, m.class)
	local cm = META[copy]
	cm.props, cm.attrs, cm.source = table.clone(m.props), table.clone(m.attrs), m.source
	for _, c in m.children do setParent(c:Clone(), copy) end
	return copy
end
function Methods:GetPropertyChangedSignal(name) return signalOf(self, "prop:" .. name) end
function Methods:GetAttribute(name) return META[self].attrs[name] end
function Methods:GetAttributes() return table.clone(META[self].attrs) end
function Methods:SetAttribute(name, value)
	if type(value) == "table" then error(`{if META[value] then "Instance" else "table"} is not a supported attribute type`, 2) end
	if META[self].attrs[name] == value then return end
	META[self].attrs[name] = value
	fire(self, "AttributeChanged", name)
	fire(self, "attr:" .. name)
end
function Methods:GetAttributeChangedSignal(name) return signalOf(self, "attr:" .. name) end
function Methods:SetNetworkOwner() end
local function tagInfo(server, tag)
	server.tagged[tag] = server.tagged[tag] or { list = {}, added = newSignal(server), removed = newSignal(server) }
	return server.tagged[tag]
end
function Methods:AddTag(tag)
	local t = tagInfo(META[self].server, tag)
	if not table.find(t.list, self) then table.insert(t.list, self) t.added:fire(self) end
end
function Methods:RemoveTag(tag)
	local t = tagInfo(META[self].server, tag)
	local i = table.find(t.list, self)
	if i then table.remove(t.list, i) t.removed:fire(self) end
end
function Methods:HasTag(tag) return table.find(tagInfo(META[self].server, tag).list, self) ~= nil end
function Methods:GetTags()
	local out = {}
	for tag, t in META[self].server.tagged do if table.find(t.list, self) then table.insert(out, tag) end end
	return out
end
function Methods:FindFirstAncestorOfClass(class)
	local at = META[self].parent
	while at do if META[at].class == class then return at end at = META[at].parent end
	return nil
end
function Methods:FindFirstAncestorWhichIsA(class)
	local at = META[self].parent
	while at do if at:IsA(class) then return at end at = META[at].parent end
	return nil
end

local nop = function() end
ClassMethods.Humanoid = {
	TakeDamage = function(self, n) self.Health = math.max(0, self.Health - n) end, MoveTo = nop, EquipTool = function(self, tool) tool.Parent = self.Parent end, UnequipTools = nop,
	GetState = function() return rbx.Enum.HumanoidStateType.Running end, ChangeState = nop, SetStateEnabled = nop,
}
local function track() return { Play = nop, Stop = nop, AdjustSpeed = nop, AdjustWeight = nop, Destroy = nop, Length = 1, IsPlaying = false } end
ClassMethods.Humanoid.LoadAnimation = track
ClassMethods.Animator = { LoadAnimation = track }
ClassMethods.Sound = { Play = nop, Stop = nop, Pause = nop }
for _, class in { "Part", "MeshPart", "UnionOperation", "WedgePart" } do
	ClassMethods[class] = { GetPivot = function(self) return self.CFrame end, PivotTo = function(self, cf) self.CFrame = cf end }
end
ClassMethods.Model = {
	GetPivot = function(self) local p = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart") return if p then p.CFrame else rbx.CFrame.new() end,
	PivotTo = function(self, cf) local p = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart") if p then p.CFrame = cf p.Position = cf.Position end end,
	SetPrimaryPartCFrame = function(self, cf) self:PivotTo(cf) end, MoveTo = function(self, v) self:PivotTo(rbx.CFrame.new(v)) end,
}
ClassMethods.RemoteEvent = { FireClient = nop, FireAllClients = nop }
ClassMethods.UnreliableRemoteEvent = ClassMethods.RemoteEvent
ClassMethods.RemoteFunction = { InvokeClient = nop }
ClassMethods.BindableEvent = { Fire = function(self, ...) fire(self, "Event", ...) end }
ClassMethods.BindableFunction = { Invoke = function(self, ...) return META[self].props.OnInvoke(...) end }

----------------------------------------------------------------- DataStores
-- What Roblox does to a value on its way into a DataStore: it becomes JSON.
local function storable(value, path, seen)
	local kind = typeof(value)
	if kind == "string" or kind == "boolean" or kind == "nil" or kind == "buffer" then return value end
	if kind == "number" then
		if value ~= value or math.abs(value) == math.huge then error(`Cannot store {value} in data store ({path})`, 0) end
		return value
	end
	if kind ~= "table" then error(`Cannot store {kind} in data store ({path}). Data stores can only accept valid UTF-8 characters.`, 0) end
	if seen[value] then error(`Cannot store a table that contains itself ({path})`, 0) end
	seen[value] = true
	local out, list = {}, #value
	for k, v in value do
		if type(k) ~= "string" and type(k) ~= "number" then error(`Cannot store a table with a {typeof(k)} as key in data store ({path})`, 0) end
		-- A table with a list part keeps only that; otherwise number keys turn into text.
		if list == 0 then out[tostring(k)] = storable(v, `{path}.{k}`, seen)
		elseif type(k) == "number" and k % 1 == 0 and k >= 1 and k <= list then out[k] = storable(v, `{path}[{k}]`, seen) end
	end
	seen[value] = nil
	return out
end
local function copy(value) return storable(value, "value", {}) end
World.copy = copy
World.EPOCH = EPOCH
function World.point() return rbx.Vector3.new(0, 5, 0) end
function World.frame() return rbx.CFrame.new(0, 5, 0) end
function World.studs(n) return rbx.Vector3.new(n, 0, 0) end

local KeyInfo = {}
KeyInfo.__index = KeyInfo
function KeyInfo:GetUserIds() return table.clone(self.ids) end
function KeyInfo:GetMetadata() return table.clone(self.meta) end
local function keyInfo(rec)
	return setmetatable({ ids = rec.ids, meta = rec.meta, Version = tostring(rec.version), CreatedTime = rec.created, UpdatedTime = rec.updated }, KeyInfo)
end

function World:put(store, key, value, ids, meta)
	local s = self.stores[store] or {}
	self.stores[store] = s
	self.version += 1
	local ms = math.floor((EPOCH + self.now) * 1000)
	s[key] = { value = value, ids = ids or {}, meta = if meta then copy(meta) else {}, version = self.version, created = if s[key] then s[key].created else ms, updated = ms }
	return s[key]
end

local function dataStore(server, id)
	local world, Store, cache = server.world, {}, server.cache
	-- kind: "read" or "write". `commit` runs at the moment Roblox applies it.
	local function request(kind, key, commit)
		if type(key) ~= "string" then key = tostring(key) end
		if key == "" or #key > 50 then error("502: API Services rejected request with error: key name must be 1 to 50 characters", 3) end
		-- trying again during an outage is not what "too many requests" is about
		if next(world.faults) == nil then table.insert(world.requests, { server = server, at = world.now, kind = kind }) end
		local wait = world.latency + if kind == "write" then server.writeDelay else 0
		server:sleep(wait / 2)
		local fault = world.faults[kind]
		if fault == "fail" then
			server:sleep(wait / 2)
			world:note(server, `DataStore {kind} of "{key}" failed`)
			error("502: API Services rejected request with error. HTTP 500 (Internal Server Error)", 3)
		end
		local ok, res = pcall(commit, key)
		server:sleep(wait / 2)
		if not ok then error(res, 3) end
		if fault == "lost reply" then
			world:note(server, `DataStore {kind} of "{key}" was saved, but the reply got lost`)
			error("504: API Services timed out waiting for a response", 3)
		end
		return table.unpack(res, 1, res.n)
	end
	local function rec(key) return (world.stores[id] or {})[key] end
	local function show(v) local ok, s = pcall(serde.encode, "json", v) return if ok then (if #s > 90 then s:sub(1, 87) .. "..." else s) else tostring(v) end
	local function save(key, value, ids, meta, how)
		local r = world:put(id, key, value, ids, meta)
		cache[id .. "/" .. key] = nil
		world:note(server, `{how} "{key}" = {show(value)}`)
		return r
	end

	function Store:GetAsync(key)
		local hit = cache[id .. "/" .. tostring(key)]
		if hit and world.now - hit.at < 4 then
			return if hit.rec then copy(hit.rec.value) else nil, if hit.rec then keyInfo(hit.rec) else nil
		end
		return request("read", key, function(k)
			local r = rec(k)
			cache[id .. "/" .. k] = { at = world.now, rec = r }
			world:note(server, `read "{k}" -> {if r then show(r.value) else "nothing saved"}`)
			if not r then return table.pack(nil, nil) end
			return table.pack(copy(r.value), keyInfo(r))
		end)
	end
	function Store:SetAsync(key, value, ids, options)
		if value == nil then error("Argument 2 missing or nil", 2) end
		local v = copy(value)
		return request("write", key, function(k) return table.pack(tostring(save(k, v, ids, options and options.meta, "saved").version)) end)
	end
	function Store:UpdateAsync(key, transform)
		return request("write", key, function(k)
			local r = rec(k)
			local co = coroutine.create(transform)
			local out = table.pack(coroutine.resume(co, if r then copy(r.value) else nil, if r then keyInfo(r) else nil))
			if not out[1] then error(out[2], 0) end
			if coroutine.status(co) ~= "dead" then error("Callbacks passed to UpdateAsync cannot yield", 0) end
			if out[2] == nil then return table.pack(nil, nil) end
			local new = save(k, copy(out[2]), out[3], out[4], "updated")
			return table.pack(copy(new.value), keyInfo(new))
		end)
	end
	function Store:IncrementAsync(key, delta, ids)
		return request("write", key, function(k)
			local r = rec(k)
			return table.pack(save(k, (if r then r.value else 0) + (delta or 1), ids, nil, "incremented").value)
		end)
	end
	function Store:RemoveAsync(key)
		return request("write", key, function(k)
			local r = rec(k)
			if r then world.stores[id][k] = nil end
			cache[id .. "/" .. k] = nil
			world:note(server, `REMOVED "{k}"`)
			return table.pack(if r then r.value else nil)
		end)
	end
	function Store:GetSortedAsync(ascending, size, min, max)
		return request("read", "sorted list", function()
			local all = {}
			for k, r in world.stores[id] or {} do
				if type(r.value) == "number" and r.value >= (min or -math.huge) and r.value <= (max or math.huge) then table.insert(all, { key = k, value = r.value }) end
			end
			table.sort(all, function(a, b) if a.value == b.value then return a.key < b.key end if ascending then return a.value < b.value end return a.value > b.value end)
			local pages, at = { IsFinished = #all <= size }, 1
			function pages:GetCurrentPage() return table.move(all, at, math.min(#all, at + size - 1), 1, {}) end
			function pages:AdvanceToNextPageAsync() at += size pages.IsFinished = at + size > #all end
			return table.pack(pages)
		end)
	end
	return setmetatable(Store, { __index = function(_, k)
		world.unsupported["DataStore:" .. tostring(k)] = true
		error(tostring(k) .. " is not pretended by Save Forge", 2)
	end })
end

local function memoryMap(server, id)
	local world, Map = server.world, {}
	world.memory[id] = world.memory[id] or {}
	local data = world.memory[id]
	local function get(k) local r = data[k] return if r and r.ends > world.now then copy(r.value) else nil end
	function Map:GetAsync(k) server:sleep(world.latency) return get(k) end
	function Map:SetAsync(k, v, ttl) server:sleep(world.latency) data[k] = { value = copy(v), ends = world.now + ttl } return true end
	function Map:RemoveAsync(k) server:sleep(world.latency) data[k] = nil end
	function Map:GetRangeAsync(direction, count)
		server:sleep(world.latency)
		local all = {}
		for k in data do local v = get(k) if v ~= nil then table.insert(all, { key = k, value = v }) end end
		table.sort(all, function(a, b) if tostring(direction):find("Descending") then return a.key > b.key end return a.key < b.key end)
		return table.move(all, 1, math.min(#all, count or 100), 1, {})
	end
	function Map:UpdateAsync(k, fn, ttl)
		server:sleep(world.latency)
		local v = fn(get(k))
		if v ~= nil then data[k] = { value = copy(v), ends = world.now + ttl } end
		return v
	end
	return Map
end

----------------------------------------------------------------- servers
local Server = {}
Server.__index = Server

function Server:resume(co, ...)
	if not self.alive or self.cancelled[co] or coroutine.status(co) ~= "suspended" then return end
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		self.world:note(self, "SCRIPT ERROR " .. tidy(err))
		table.insert(self.world.errors, tidy(err))
	end
end
function Server:spawn(fn, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	self:resume(co, ...)
	return co
end
function Server:sleep(seconds)
	local co, start = coroutine.running(), self.world.now
	self.world:at(start + math.max(seconds or 0, 1 / 30), function() self:resume(co) end)
	coroutine.yield()
	return self.world.now - start
end

local function build(server, spec, parent)
	local inst = newInstance(server, spec.class, spec.name)
	local m = META[inst]
	m.source, m.attrs = spec.source, table.clone(spec.attrs or {})
	if spec.value ~= nil then m.props.Value = spec.value end
	if spec.disabled then m.props.Enabled = false end
	for k, v in spec.props or {} do m.props[k] = v end
	setParent(inst, parent)
	for _, tag in spec.tags or {} do inst:AddTag(tag) end
	for _, c in spec.children do build(server, c, inst) end
	return inst
end

local function makeRandom()
	local R = {}
	function R:NextInteger(a, b) return math.random(a, b) end
	function R:NextNumber(a, b) return (a or 0) + math.random() * ((b or 1) - (a or 0)) end
	function R:Shuffle(t) for i = #t, 2, -1 do local j = math.random(i) t[i], t[j] = t[j], t[i] end end
	function R:Clone() return R end
	return R
end

function World:server(name, tree)
	local world = self
	local server = setmetatable({ world = world, name = name, alive = true, cancelled = setmetatable({}, { __mode = "k" }), cache = {}, writeDelay = 0, tagged = {}, closing = {}, players = {}, modules = {}, services = {} }, Server)
	table.insert(world.servers, server)
	world:note(server, "server starts")

	local game = newInstance(server, "DataModel", "Game")
	server.game = game
	local function service(class)
		if not server.services[class] then
			local s = newInstance(server, class)
			server.services[class] = s
			setParent(s, game)
		end
		return server.services[class]
	end
	server.service = service
	ClassMethods.DataModel = { GetService = function(g, class) return META[g].server.service(class) end, FindService = function(g, class) return META[g].server.service(class) end,
		BindToClose = function(g, fn) table.insert(META[g].server.closing, fn) end, IsLoaded = function() return true end }
	local gp = META[game].props
	gp.PlaceId, gp.GameId, gp.JobId, gp.PlaceVersion, gp.CreatorId, gp.PrivateServerId, gp.PrivateServerOwnerId = 1, 1, "job-" .. name, 1, 999, "", 0

	local function methods(class, list) local p = META[service(class)].props for k, v in list do p[k] = v end end
	methods("Players", {
		MaxPlayers = 20, CharacterAutoLoads = true, RespawnTime = 5,
		GetPlayers = function() return table.clone(server.players) end,
		GetPlayerByUserId = function(_, id) for _, p in server.players do if p.UserId == id then return p end end return nil end,
		GetPlayerFromCharacter = function(_, char) for _, p in server.players do if char ~= nil and p.Character == char then return p end end return nil end,
		BanAsync = function(_, config) for _, id in config.UserIds or {} do for _, p in table.clone(server.players) do if p.UserId == id then p:Kick(config.DisplayReason) end end end end,
		 GetNameFromUserIdAsync = function(_, id) return "Player" .. id end, GetUserThumbnailAsync = function() return "", true end,
	})
	META[service("Players")].nilable = { LocalPlayer = true }
	methods("RunService", { IsServer = function() return true end, IsClient = function() return false end, IsStudio = function() return false end, IsRunning = function() return true end, IsRunMode = function() return false end, IsEdit = function() return false end })
	methods("HttpService", {
		GenerateGUID = function(_, braces)
			world.guid += 1
			local s = string.format("%08X-0000-4000-8000-%012X", world.guid, world.guid)
			return if braces == false then s else `\{{s}\}`
		end,
		JSONEncode = function(_, v) return if type(v) == "table" and next(v) == nil then "[]" else serde.encode("json", copy(v)) end, JSONDecode = function(_, s) return serde.decode("json", s) end, UrlEncode = function(_, s) return net.urlEncode(s) end,
	})
	local function storeId(a, b) return tostring(a) .. (if b and b ~= "global" then "/" .. tostring(b) else "") end
	methods("DataStoreService", {
		GetDataStore = function(_, n, scope) return dataStore(server, storeId(n, scope)) end,
		GetGlobalDataStore = function() return dataStore(server, "global") end,
		GetOrderedDataStore = function(_, n, scope) return dataStore(server, "ordered:" .. storeId(n, scope)) end,
		GetRequestBudgetForRequestType = function() return 60 + 10 * #server.players end,
	})
	methods("MemoryStoreService", { GetSortedMap = function(_, n) return memoryMap(server, "sorted:" .. n) end, GetHashMap = function(_, n) return memoryMap(server, "hash:" .. n) end })
	methods("MessagingService", {
		SubscribeAsync = function(_, topic, fn)
			server:sleep(world.latency)
			world.topics[topic] = world.topics[topic] or {}
			local sub = { server = server, fn = fn, on = true }
			table.insert(world.topics[topic], sub)
			return { Disconnect = function() sub.on = false end, Connected = true }
		end,
		PublishAsync = function(_, topic, data)
			local d = copy(data)
			server:sleep(world.latency)
			for _, sub in world.topics[topic] or {} do
				world:at(world.now + 0.5, function() if sub.on then sub.server:spawn(sub.fn, { Data = d, Sent = EPOCH + world.now }) end end)
			end
		end,
	})
	methods("MarketplaceService", { UserOwnsGamePassAsync = function() server:sleep(world.latency) return false end, PlayerOwnsAsset = function() return false end, PromptProductPurchase = nop, PromptGamePassPurchase = nop,
		GetProductInfo = function(_, id) return { Name = "Product", PriceInRobux = 1, AssetId = id } end })
	META[service("MarketplaceService")].nilable = { ProcessReceipt = true }
	methods("CollectionService", {
		GetTagged = function(_, tag) return table.clone(tagInfo(server, tag).list) end,
		GetInstanceAddedSignal = function(_, tag) return tagInfo(server, tag).added end, GetInstanceRemovedSignal = function(_, tag) return tagInfo(server, tag).removed end,
		HasTag = function(_, i, tag) return i:HasTag(tag) end, AddTag = function(_, i, tag) i:AddTag(tag) end, RemoveTag = function(_, i, tag) i:RemoveTag(tag) end, GetTags = function(_, i) return i:GetTags() end,
	})
	methods("Debris", { AddItem = function(_, i, t) world:at(world.now + (t or 10), function() if server.alive then i:Destroy() end end) end })
	methods("TweenService", { Create = function(_, i, info, goal)
		local done = newSignal(server)
		return { Completed = done, Cancel = nop, Pause = nop, Destroy = nop, Play = function()
			world:at(world.now + (info.Time or 1), function() if not server.alive then return end pcall(function() for k, v in goal do i[k] = v end end) done:fire(rbx.Enum.PlaybackState.Completed) end)
		end }
	end })
	methods("TextService", { FilterStringAsync = function(_, text)
		server:sleep(world.latency)
		return { GetNonChatStringForBroadcastAsync = function() return text end, GetNonChatStringForUserAsync = function() return text end, GetChatForUserAsync = function() return text end }
	end })
	methods("BadgeService", { AwardBadge = function() return true end, UserHasBadgeAsync = function() return false end })
	methods("PhysicsService", { RegisterCollisionGroup = nop, CollisionGroupSetCollidable = nop })
	methods("Workspace", { DistributedGameTime = 0, GetServerTimeNow = function() return EPOCH + world.now end,
		-- nothing is solid here: rays and boxes meet nothing
		Raycast = nop, GetPartBoundsInRadius = function() return {} end, GetPartBoundsInBox = function() return {} end, GetPartsInPart = function() return {} end })
	service("Workspace").Name = "Workspace"
	META[service("Workspace")].nilable = { CurrentCamera = true }
	for _, class in { "ReplicatedStorage", "ServerStorage", "ServerScriptService", "StarterGui", "StarterPlayer", "StarterPack", "Lighting", "SoundService", "ReplicatedFirst", "Teams", "TeleportService" } do service(class) end
	methods("Lighting", { ClockTime = 14, Brightness = 2 })

	for _, spec in tree do
		local s = service(spec.name)
		for _, c in spec.children do build(server, c, s) end
	end

	-- globals every script gets
	local env: any = {
		assert = assert, error = error, getmetatable = getmetatable, ipairs = ipairs, next = next, pairs = pairs, pcall = pcall, rawequal = rawequal,
		rawget = rawget, rawlen = rawlen, rawset = rawset, select = select, setmetatable = setmetatable, tonumber = tonumber, tostring = tostring,
		unpack = table.unpack, xpcall = xpcall,
	}
	env.vector = vector
	env.newproxy = function(meta) return if meta then setmetatable({}, {}) else {} end
	env.TweenInfo = { new = function(t) return { Time = t or 1 } end }
	env.RaycastParams, env.OverlapParams, env.SharedTable = { new = function() return {} end }, { new = function() return {} end }, { new = function(t) return t or {} end }
	-- Say so when a script needs a Roblox global that is missing here.
	setmetatable(env, { __index = function(_, k)
		if table.find({ "CatalogSearchParams", "FloatCurveKey", "RotationCurveKey", "PathWaypoint", "Path2DControlPoint", "Secret", "Content", "PluginManager", "settings", "UserSettings", "stats", "version", "loadstring" }, k) then world.unsupported["global " .. k] = true end
		return nil
	end })
	env.math, env.string, env.table, env.bit32, env.utf8, env.buffer, env.coroutine, env._VERSION = math, string, table, bit32, utf8, buffer, coroutine, _VERSION
	for _, k in { "Vector3", "Vector2", "CFrame", "Color3", "BrickColor", "UDim", "UDim2", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Enum", "Rect", "Ray", "Region3", "PhysicalProperties", "Font", "Vector3int16", "Vector2int16", "Region3int16", "Faces", "Axes" } do env[k] = (rbx :: any)[k] end
	-- the world picks the luck, so that a test can be repeated
	env.math = table.clone(math)
	env.math.randomseed = nop
	local realTypeof = typeof
	env.typeof = function(v)
		if type(v) == "table" then
			if META[v] then return "Instance" end
			if getmetatable(v) == Signal then return "RBXScriptSignal" end
		end
		return realTypeof(v)
	end
	env.type = function(v) return if type(v) == "table" and META[v] then "userdata" else type(v) end
	env.game, env.Game, env.workspace, env.Workspace = game, game, service("Workspace"), service("Workspace")
	env._G, env.shared = {}, {}
	server.globals = env._G
	env.Instance = { new = function(class, parent) local i = newInstance(server, class) if parent then setParent(i, parent) end return i end }
	env.Random = { new = makeRandom }
	env.tick = function() return EPOCH + world.now end
	env.time = function() return world.now end
	env.elapsedTime = env.time
	env.os = { time = function(t) return if t then os.time(t) else EPOCH + math.floor(world.now) end, clock = function() return world.now end, date = function(f, t) return os.date(f, t or EPOCH + math.floor(world.now)) end, difftime = function(a, b) return a - (b or 0) end }
	local function stamp(t) return { UnixTimestamp = math.floor(t), UnixTimestampMillis = math.floor(t * 1000), ToIsoDate = function() return os.date("!%Y-%m-%dT%H:%M:%SZ", math.floor(t)) end } end
	env.DateTime = { now = function() return stamp(EPOCH + world.now) end, fromUnixTimestamp = stamp }
	env.debug = { traceback = function(m) return tostring(m or "") end, info = function() return "" end, profilebegin = nop, profileend = nop, setmemorycategory = nop }
	local newInst = env.Instance.new
	env.Instance.new = function(class, parent)
		if class == "DataStoreSetOptions" then return { SetMetadata = function(self, m) self.meta = m end } end
		if class == "DataStoreOptions" then return { AllScopes = false, SetExperimentalFeatures = nop } end
		return newInst(class, parent)
	end
	local function out(kind) return function(...)
		local t = table.pack(...)
		for i = 1, t.n do t[i] = tostring(t[i]) end
		world:note(server, kind .. table.concat(t, " ", 1, t.n))
	end end
	env.print, env.warn = out("print: "), out("warn: ")
	env.task = {
		wait = function(s) return server:sleep(s) end,
		spawn = function(f, ...) return server:spawn(f, ...) end,
		defer = function(f, ...)
			local co, a = if type(f) == "thread" then f else coroutine.create(f), table.pack(...)
			world:at(world.now, function() server:resume(co, table.unpack(a, 1, a.n)) end)
			return co
		end,
		delay = function(s, f, ...)
			local co, a = if type(f) == "thread" then f else coroutine.create(f), table.pack(...)
			world:at(world.now + (s or 0), function() server:resume(co, table.unpack(a, 1, a.n)) end)
			return co
		end,
		cancel = function(co) server.cancelled[co] = true end,
		synchronize = nop, desynchronize = nop,
	}
	env.wait = function(s) return server:sleep(math.max(s or 0, 0.03)), EPOCH + world.now end
	env.spawn = function(f) env.task.defer(f) end
	env.delay = function(s, f) env.task.delay(s, f) end

	local function load(inst)
		local m = META[inst]
		local e = table.clone(env)
		e.script = inst
		e.require = function(target)
			if type(target) == "string" then
				local at = inst
				for part in target:gmatch("[^/]+") do
					if part == "." or part == ".." then at = META[at].parent
					elseif part == "@self" then at = inst
					elseif part == "@game" then at = game
					else at = at:FindFirstChild(part) or error(`require: cannot find "{target}"`, 2) end
				end
				target = at
			end
			return server:require(target)
		end
		e.getfenv, e.setfenv = function() return e end, nop
		e.loadstring = nil
		return luau.load(m.source or "", { debugName = fullName(inst), environment = e, injectGlobals = false })
	end
	function server:runScripts(root)
		for _, s in root:GetDescendants() do
			if META[s].class == "Script" and META[s].props.Enabled ~= false then self:spawn(function() load(s)() end) end
		end
	end
	function server:require(inst)
		if type(inst) == "number" then world.unsupported["require(asset id)"] = true error("require by asset id does not work offline", 2) end
		if not META[inst] or META[inst].class ~= "ModuleScript" then error("Attempted to call require with invalid argument(s).", 2) end
		local mod = self.modules[inst]
		if not mod then
			mod = { done = false }
			self.modules[inst] = mod
			local ok, res = pcall(function() return load(inst)() end)
			mod.done, mod.ok, mod.value = true, ok, res
			if not ok then self.world:note(self, "SCRIPT ERROR " .. tidy(res)) table.insert(self.world.errors, tidy(res)) end
		end
		while not mod.done do self:sleep(0) end
		if not mod.ok then error("Requested module experienced an error while loading", 2) end
		return mod.value
	end
	function server:find(path)
		local at = game
		for part in path:gmatch("[^%.]+") do
			at = at:FindFirstChild(part) or error(`cannot find "{path}" in the game (stopped at "{part}")`, 0)
		end
		return at
	end
	function server:start(only)
		local scripts = {}
		if only then
			for _, p in only do table.insert(scripts, self:find(p)) end
		else
			for _, place in { "ServerScriptService", "Workspace" } do
				for _, s in service(place):GetDescendants() do
					if META[s].class == "Script" and META[s].props.Enabled ~= false then table.insert(scripts, s) end
				end
			end
		end
		for _, s in scripts do
			self:spawn(function() load(s)() end)
		end
		local beat = META[service("RunService")]
		local function tick()
			if not self.alive then return end
			for _, k in { "Heartbeat", "Stepped", "PreSimulation", "PostSimulation" } do
				if beat.signals[k] and #beat.signals[k].list > 0 then if k == "Stepped" then beat.signals[k]:fire(world.now, 0.1) else beat.signals[k]:fire(0.1) end end
			end
			world:at(world.now + 0.1, tick)
		end
		tick()
		return #scripts
	end
	return server
end

-- Returns the player. `player.gone` in the wrapper tells when they left.
function Server:join(userId, name)
	name = name or "Player" .. userId
	local p = newInstance(self, "Player", name)
	local m = META[p]
	local props = m.props
	props.UserId, props.DisplayName, props.AccountAge, props.MembershipType, props.FollowUserId, props.LocaleId = userId, name, 100, rbx.Enum.MembershipType.None, 0, "en-us"
	m.nilable = { Character = true, Team = true }
	local who = { inst = p, server = self, gone = false, kicked = nil }
	props.Kick = function(_, msg)
		if who.gone or who.kicked then return end
		who.kicked = msg or "kicked"
		self.world:note(self, `player is kicked: {who.kicked}`)
		self.world:at(self.world.now + 0.05, function() self:leave(who) end)
	end
	props.LoadCharacter, props.LoadCharacterAsync = nop, nop
	props.IsInGroup, props.GetRankInGroup, props.GetRoleInGroup = function() return false end, function() return 0 end, function() return "Guest" end
	props.IsInGroupAsync, props.GetRankInGroupAsync = props.IsInGroup, props.GetRankInGroup
	props.GetJoinData = function() return {} end
	props.IsFriendsWith = function() return false end
	for _, c in { "PlayerGui", "Backpack", "PlayerScripts" } do setParent(newInstance(self, c), p) end
	props.GetNetworkPing = function() return 0.05 end
	props.DistanceFromCharacter = function(_, point) local c = props.Character return if c and c.PrimaryPart then (c.PrimaryPart.Position - point).Magnitude else 0 end
	table.insert(self.players, p)
	self.world:note(self, "player joins")
	setParent(p, self.service("Players"))
	fire(self.service("Players"), "PlayerAdded", p)
	self.world:at(self.world.now + 0.5, function()
		if who.gone or not self.alive then return end
		local char, hum, root = newInstance(self, "Model", p.Name), newInstance(self, "Humanoid"), newInstance(self, "Part", "HumanoidRootPart")
		for k, v in { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2 } do META[hum].props[k] = v end
		META[root].props.Position, META[root].props.CFrame = rbx.Vector3.new(0, 5, 0), rbx.CFrame.new(0, 5, 0)
		META[char].props.PrimaryPart = root
		setParent(hum, char) setParent(root, char) setParent(char, self.service("Workspace"))
		props.Character = char
		local pack = p:FindFirstChild("Backpack")
		for _, tool in if pack then self.service("StarterPack"):GetChildren() else {} do
			local copy = tool:Clone()
			setParent(copy, pack)
			self:runScripts(copy)
		end
		fire(p, "CharacterAdded", char)
	end)
	return who
end

function Server:leave(who)
	if who.gone or not self.alive then return end
	who.gone = true
	self.world:note(self, "player leaves")
	fire(self.service("Players"), "PlayerRemoving", who.inst)
	local i = table.find(self.players, who.inst)
	if i then table.remove(self.players, i) end
	self.world:at(self.world.now, function() if not self.alive then return end local c = who.inst.Character if c then c:Destroy() end who.inst:Destroy() end)
end

-- The server vanishes: nothing else runs, and a save that had not reached Roblox is lost.
function Server:crash(quiet)
	if not quiet then self.world:note(self, "SERVER CRASHES") end
	self.alive = false
end

-- A normal shutdown: players leave, BindToClose runs, 30 seconds at most.
function Server:shutdown(everyone)
	self.world:note(self, "server shuts down")
	local left = #self.closing
	for _, fn in self.closing do self:spawn(function() pcall(fn) left -= 1 end) end
	for _, who in everyone do self:leave(who) end
	self.world:run(30, function() return left <= 0 end)
	self.world:note(self, "server is gone")
	self.alive = false
end

function Server:listens(remote)
	local m = META[remote]
	return m.props.OnServerInvoke ~= nil or (m.signals.OnServerEvent ~= nil and #m.signals.OnServerEvent.list > 0)
end

-- What a client's FireServer or InvokeServer does. Functions do not survive the trip.
function Server:fromClient(remote, who, ...)
	local a = table.pack(...)
	for i = 1, a.n do if type(a[i]) == "function" then a[i] = nil end end
	if META[remote].class == "RemoteFunction" then
		local fn = META[remote].props.OnServerInvoke
		if fn then self:spawn(function() fn(who.inst, table.unpack(a, 1, a.n)) end) end
	else
		fire(remote, "OnServerEvent", who.inst, table.unpack(a, 1, a.n))
	end
end

-- Run test code inside a server and give back what it returns.
function Server:call(fn, timeout)
	local res
	self:spawn(function() res = table.pack(pcall(fn)) end)
	self.world:run(timeout or 60, function() return res ~= nil end)
	if not res then return false, "took too long" end
	return table.unpack(res, 1, res.n)
end

return World

-- Cheat Forge: play a cheater against a game's own server scripts, offline.
--   lune run cheatforge.luau <game> [--config cheat-test.luau] [--only remote] [--skip a,b] [--calls 400]
local process = require("@lune/process")
local fs = require("@lune/fs")
local stdio = require("@lune/stdio")
local World = require("./world")
local Source = require("./source")

local args: any = { calls = "400", nohuge = "" }
do
	local i, a = 1, process.args
	while a[i] do
		if a[i] == "--" then -- separator from cheat.py
		elseif a[i]:sub(1, 2) == "--" then args[a[i]:sub(3)] = a[i + 1] i += 1
		else args.game = a[i] end
		i += 1
	end
end
local NAN, HUGE = 0 / 0, math.huge
local CHEATER, VICTIM = {}, {} -- stand for the two players until a world exists

local function listed(text, name)
	for w in (text or ""):gmatch("[^,]+") do if name:lower():find(w:lower(), 1, true) then return true end end
	return false
end

----------------------------------------------------------------- what to send
-- Words the game itself uses (item names, table keys) get past "does it exist" checks.
local function words(tree)
	local score = {}
	local function add(w, n) if w and #w > 0 and #w <= 40 and not w:find("[\n\\%%/]") then score[w] = (score[w] or 0) + n end end
	local function go(spec)
		local src = spec.source
		if src then
			for call in src:gmatch(":%s*[FI][in][rv][eo][kS]?[%w]*Server%s*(%b())") do for w in call:gmatch('["\']([^"\'\n]+)["\']') do add(w, 50) end end
			for w in src:gmatch("([%a_][%w_]*)%s*=%s*{") do add(w, 8) end
			for w in src:gmatch("[{,\n]%s*([%a_][%w_]*)%s*=%s*%d") do add(w, 8) end
			for w in src:gmatch("function%s+[%w_]+[%.:]([%w_]+)%s*%(") do add(w, 8) end
			for w in src:gmatch("[{,\n]%s*([%a_][%w_]*)%s*=%s*function") do add(w, 8) end
			for w in src:gmatch("[{,\n]%s*([%a_][%w_]*)%s*=%s*true") do add(w, 8) end
			for w in src:gmatch("[{,\n]%s*([%a_][%w_]*)%s*=%s*[\"']") do add(w, 4) end
			for w in src:gmatch('%[%s*["\']([^"\'\n]+)["\']%s*%]') do add(w, 8) end
			for w in src:gmatch('==%s*["\']([^"\'\n]+)["\']') do add(w, 10) end
			for w in src:gmatch('["\']([%w_ %-]+)["\']') do add(w, 1) end
		elseif spec.class ~= "RemoteEvent" and spec.class ~= "RemoteFunction" then add(spec.name, if spec.class == "Tool" or spec.class == "Model" then 9 else 2) end
		for _, c in spec.children do go(c) end
	end
	for _, s in tree do for _, c in s.children do go(c) end end
	local list = {}
	for w in score do table.insert(list, w) end
	table.sort(list, function(a, b) if score[a] == score[b] then return a < b end return score[a] > score[b] end)
	return table.move(list, 1, math.min(#list, 40), 1, {})
end

-- What the handler takes: function(player, a, b) next to the remote's name. Returns how
-- many values, and for values used as tables (data.Item) their field names.
local NOT_FIELDS = {}
for w in ("Parent Character Position CFrame Name Humanoid UserId X Y Z Size PrimaryPart HumanoidRootPart Magnitude Unit Backpack ClassName leaderstats DisplayName"):gmatch("%S+") do NOT_FIELDS[w] = true end
local function shape(tree, name)
	local most, found, fields = 0, false, {}
	local safe = name:lower():gsub("%p", "%%%0")
	local function handler(src, at, list)
		found = true
		local n = 0
		for param in src:sub(at, at + #list - 1):gmatch("[^,]+") do
			if param:find("...", 1, true) then n += 3 continue end
			local p = param:match("^%s*([%w_]+)")
			if p and n > 0 then
				for field, after in src:sub(at, at + 4000):gmatch("%f[%w_]" .. p .. "%.([%a_][%w_]*)%s*(.?)") do
					if not NOT_FIELDS[field] and after ~= "(" then fields[n] = fields[n] or {} fields[n][field] = true end
				end
			end
			n += 1
		end
		most = math.max(most, n - 1)
	end
	local function go(spec)
		if spec.source then
			local src, low = spec.source, spec.source:lower()
			local lead = safe .. "[%w_%.%s\"'%]%)]-onserver%w+%s*"
			for at, list in low:gmatch(lead .. "[:=][%s%w]*%(?%s*function%s*%(()([^)]*)%)") do handler(src, at, list) end
			for _, tail in { ":%s*connect%s*%(%s*([%w_%.]+)%s*%)", "=%s*([%w_%.]+)" } do
				for named in low:gmatch(lead .. tail) do
					local last = named:match("([%w_]+)$")
					if not last or last == "function" then continue end
					for at, list in low:gmatch("function%s+[%w_%.:]-%f[%w_]" .. last .. "%s*%(()([^)]*)%)") do handler(src, at, list) end
					for at, list in low:gmatch("%f[%w_]" .. last .. "%s*=%s*function%s*%(()([^)]*)%)") do handler(src, at, list) end
				end
			end
			for call in low:gmatch(safe .. "[\"'%]%)]*%s*:%s*%a+server%s*(%b())") do
				found = true
				local n = 0
				for _ in call:sub(2, -2):gsub("%b{}", ""):gsub("%b()", ""):gmatch("[^,]+") do n += 1 end
				most = math.max(most, n)
			end
		end
		for _, c in spec.children do go(c) end
	end
	for _, s in tree do go(s) end
	return if found then math.min(most, 6) else 3, fields
end

local function show(v)
	if v == CHEATER then return "game.Players.Cheater" elseif v == VICTIM then return "game.Players.Victim"
	elseif v == "{name}" then return '"Victim"' elseif v == "{me}" then return '"Cheater"' elseif v == "{id}" then return "victim.UserId" elseif v == "nil" then return "nil"
	elseif type(v) == "string" then return string.format("%q", v)
	elseif type(v) == "table" then
		if v.label then return v.label end
		local out = {}
		for k, x in v.fields or {} do table.insert(out, `{k} = {show(x)}`) end
		table.sort(out)
		return "{" .. table.concat(out, ", ") .. "}"
	elseif v ~= v then return "0/0" elseif v == HUGE then return "math.huge" elseif v == -HUGE then return "-math.huge" end
	return tostring(v)
end
local function showCall(remote, class, c)
	local out, last = {}, 0
	for i = 1, c.n do if c[i] ~= nil and c[i] ~= "nil" then last = i end end
	for i = 1, last do out[i] = if c[i] == nil then "nil" else show(c[i]) end
	return `{remote}:{if class == "RemoteFunction" then "InvokeServer" else "FireServer"}({table.concat(out, ", ")})`
end

local NUMBERS = { -1000, 1, 0, 1e6, NAN, HUGE, -1, 0.5, -HUGE, 5, 1e15 }
local COUNTS = { "amount", "quantity", "qty", "count", "num", "price", "cost", "level", "slot", "reward", "coin", "cash", "money", "gem", "damage", "index", "id", "value", "total", "bet" }
local function plan(pool, objects, n, fields, limit, noHuge)
	local numbers = {}
	for _, v in NUMBERS do if not (noHuge and (v ~= v or math.abs(v) > 1000)) then table.insert(numbers, v) end end
	local big = if noHuge then 1000 else 1e6
	local odd = { CHEATER, VICTIM, "{name}", "{me}", "{id}", true, false, "nil", { fields = {} }, "", "x" }
	for _, o in objects do table.insert(odd, o) end
	local calls, seen, room = {}, {}, limit
	local function add(c)
		local parts = {}
		for i = 1, n do parts[i] = if c[i] == nil then "" else show(c[i]) end
		local key = table.concat(parts, "|")
		if not seen[key] and #calls < room then seen[key] = true c.n = n table.insert(calls, c) end
	end
	add({})
	if n == 0 then return calls end
	local all = {}
	for _, l in { numbers, odd, pool } do for _, v in l do table.insert(all, v) end end
	for _, v in all do for at = 1, math.min(n, 2) do local c = {} c[at] = v add(c) end end

	-- a table with the fields the handler reads, and maybe a command before it
	local function filled(names, word, number, target)
		local t = {}
		for f in names do
			local low, isCount = f:lower(), false
			for _, w in COUNTS do if low:find(w, 1, true) then isCount = true end end
			t[f] = if isCount then number elseif low:find("player") or low:find("target") then target else word
		end
		return { fields = t }
	end
	if next(fields) then
		room = limit * 2
		for _, num in { numbers[1], 1, big, 0 } do
			for w = 1, math.min(#pool, 14) do
				for command = 0, if fields[1] then 0 else math.min(#pool, 8) do
					local c = {}
					for i, names in fields do if i <= n then c[i] = filled(names, pool[w], num, VICTIM) end end
					if command > 0 then c[1] = pool[command] end
					add(c)
				end
			end
		end
	end
	if n >= 2 then
		-- the usual shapes: (what, how many), (who, how many), (who, what)
		local firsts = { VICTIM, "{name}", "{id}" }
		for _, o in objects do table.insert(firsts, o) end
		for _, w in pool do table.insert(firsts, w) end
		local half = #calls + limit / 2
		for _, num in numbers do
			for _, f in firsts do
				add({ f, num, if n > 2 then 1 else nil })
				if #calls < half then add({ num, f }) end
			end
		end
		room += 150
		for w = 1, math.min(#pool, 12) do for _, who in { VICTIM, "{name}", "{id}" } do add({ pool[w], who }) end end
	end
	if n >= 3 then
		-- (command, who, how much)
		room += 200
		for w = 1, math.min(#pool, 12) do
			for _, who in { CHEATER, "{me}", VICTIM, "{name}", "{id}" } do
				add({ pool[w], who, big })
				add({ who, pool[w], big })
			end
		end
	end
	room = math.max(room, #calls + 50)
	for _ = 1, limit * 4 do
		local c = {}
		for i = 1, n do c[i] = if math.random() < 0.45 then numbers[math.random(#numbers)] elseif #pool > 0 and math.random() < 0.6 then pool[math.random(#pool)] else odd[math.random(#odd)] end
		add(c)
	end
	return calls
end

-- Every number in a call, also inside tables, and a copy of the call with one replaced.
local function numbersIn(c)
	local out = {}
	for i = 1, c.n do
		local v = c[i]
		if type(v) == "number" then table.insert(out, { at = i, v = v })
		elseif type(v) == "table" and v.fields then for k, x in v.fields do if type(x) == "number" then table.insert(out, { at = i, field = k, v = x }) end end end
	end
	table.sort(out, function(a, b) return if a.at == b.at then tostring(a.field) < tostring(b.field) else a.at < b.at end)
	return out
end
local function with(c, slot, v)
	local n = table.clone(c)
	if slot.field then
		local f = table.clone(c[slot.at].fields)
		f[slot.field] = v
		n[slot.at] = { fields = f }
	else n[slot.at] = v end
	return n
end

local function named(key, list)
	local low = (key:match("[^%.]+$") or key):lower()
	for w in list:gmatch("%S+") do if low:find(w, 1, true) then return true end end
	return false
end
local MONEY = "coin cash money gem gold credit token buck diamond currency balance"
local EARNED = "level rebirth stage win kill xp exp streak rank time prestige death ko"
local function isMoney(key) return named(key, MONEY) or (key:find("^leaderstats") ~= nil) end

----------------------------------------------------------------- the pretend game
local function main()
	if not args.game then error("usage: cheat.py test <place file, folder or script>", 0) end
	local tree = Source.load(args.game)
	local dir = if fs.isDir(args.game) then args.game else args.game:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
	local cfgPath = args.config
	for _, n in { "cheat-test.luau", "save-test.luau" } do if not cfgPath and fs.isFile(dir .. "/" .. n) then cfgPath = dir .. "/" .. n end end
	local cfg = if cfgPath then Source.config(cfgPath) else {}
	local Give = cfg.Give or cfg.Add

	local gaps, startErrors = {}, {}
	local seed, noHuge = 1, false
	-- A place in the game as names with a number, since names can repeat or contain dots.
	local function locate(inst)
		local way, dup = {}, false
		local at = inst
		while at.Parent do
			local nth = 0
			for _, s in at.Parent:GetChildren() do
				if s.Name == at.Name then nth += 1 end
				if s == at then break end
			end
			if nth > 1 then dup = nth end
			table.insert(way, 1, { name = at.Name, nth = nth })
			at = at.Parent
		end
		return function(g)
			local here = g.server.game
			for _, step in way do
				local nth, nextOne = 0, nil
				for _, s in here:GetChildren() do if s.Name == step.name then nth += 1 if nth == step.nth then nextOne = s break end end end
				if not nextOne then return nil end
				here = nextOne
			end
			return here
		end, dup
	end
	local function setup(rich, remote)
		math.randomseed(seed)
		local w = World.new()
		local s = w:server("Server", tree)
		s:start(cfg.Scripts)
		w:run(3)
		local g = { world = w, server = s, cheater = s:join(8675301, "Cheater"), victim = s:join(8675302, "Victim") }
		g.ctx = { game = s.game, shared = s.globals, require = function(path) return s:require(s:find(path)) end }
		w:run(20)
		if #startErrors == 0 then startErrors = table.clone(w.errors) end
		-- the victim always owns something that can be stolen
		for _, who in { g.cheater, g.victim } do
			if who == g.cheater and not rich then continue end
			s:call(function()
				if Give then Give(who.inst, 10000, g.ctx) return end
				local ls = who.inst:FindFirstChild("leaderstats")
				for _, v in who.inst:GetDescendants() do
					if (v:IsA("IntValue") or v:IsA("NumberValue")) and (named(v.Name, MONEY) or (v.Parent == ls and not named(v.Name, EARNED))) then v.Value += 10000 end
				end
				for k, v in who.inst:GetAttributes() do if type(v) == "number" and named(k, MONEY) then who.inst:SetAttribute(k, v + 10000) end end
			end, 5)
		end
		w:run(2)
		-- they stand 500 studs apart, so nothing should be able to hit
		local far = g.victim.inst.Character and g.victim.inst.Character:FindFirstChild("HumanoidRootPart")
		if far then far.CFrame += World.studs(500) end
		if remote then
			g.remote = remote.find(g)
			-- a tool's remote is used with the tool in the hand
			local tool = g.remote and g.remote:FindFirstAncestorOfClass("Tool")
			if tool and tool.Parent and tool.Parent.Name == "Backpack" and g.cheater.inst.Character then tool.Parent = g.cheater.inst.Character end
		end
		-- player data kept in folders named after the player
		g.folders = { [g.cheater] = {}, [g.victim] = {} }
		g.known = {}
		for _, d in s.game:GetDescendants() do
			g.known[d] = d:GetFullName()
			for who, list in g.folders do
				if (d.Name == who.inst.Name or d.Name == tostring(who.inst.UserId)) and d ~= who.inst and d.ClassName == "Folder" then table.insert(list, d) end
			end
		end
		g.gone = {}
		s.onDestroy = function(i) if g.known[i] then g.gone[i] = g.known[i] end end
		return g
	end

	-- Everything a player owns, as a flat list of name = value.
	local function look(g, who)
		local out = {}
		if who.gone or who.kicked then return { ["in the game"] = false } end
		out["in the game"] = true
		local function flat(prefix, v, depth)
			if type(v) == "table" and depth < 5 then for k, x in v do flat(prefix .. "." .. tostring(k), x, depth + 1) end
			elseif type(v) == "number" then
				-- "last used at" and "sent by" say nothing about what a player owns
				local now = g.world.now
				if math.abs(v - World.EPOCH - now) < 40 * 86400 or v == 8675301 or v == 8675302 then return end
				if math.abs(v - now) < 40 and named(prefix, "last time tick cool used clock") then return end
				out[prefix] = v
			elseif type(v) == "string" or type(v) == "boolean" then out[prefix] = v end
		end
		local function scan(root)
			for _, d in root:GetDescendants() do
				if d:IsA("ValueBase") then if d.ClassName ~= "ObjectValue" then flat((d:GetFullName():gsub("^Players%.%w+%.", "")), d.Value, 0) end end
			end
		end
		scan(who.inst)
		for _, f in g.folders[who] do scan(f) end
		for k, v in who.inst:GetAttributes() do flat("attribute " .. k, v, 0) end
		for _, place in { who.inst:FindFirstChild("Backpack"), who.inst.Character } do
			for _, d in if place then place:GetChildren() else {} do
				if d.ClassName ~= "Humanoid" and d.ClassName ~= "Part" and not d:IsA("ValueBase") then out["item " .. d.Name] = (out["item " .. d.Name] or 0) + 1 end
			end
		end
		local hum = who.inst.Character and who.inst.Character:FindFirstChildOfClass("Humanoid")
		if hum then out.Health, out.WalkSpeed, out.MaxHealth = hum.Health, hum.WalkSpeed, hum.MaxHealth end
		if cfg.Get then
			local ok, v = g.server:call(function() return cfg.Get(who.inst, g.ctx) end, 5)
			if ok then flat("data", v, 0) end
		end
		return out
	end

	local WAIT = 6 -- seconds the server gets to finish what a call started
	local function send(g, remote, c, wait)
		local function real(v)
			if v == CHEATER then return g.cheater.inst elseif v == VICTIM then return g.victim.inst elseif v == "{name}" then return "Victim" elseif v == "{me}" then return "Cheater" elseif v == "{id}" then return 8675302 elseif v == "nil" then return nil end
			if type(v) ~= "table" then return v end
			if v.get then return v.get(g) end
			local t = {}
			for k, x in v.fields do t[k] = real(x) end
			return t
		end
		local values = {}
		for i = 1, c.n do values[i] = real(c[i]) end
		-- cheat.py reads this line when a call never comes back
		stdio.ewrite(`~{remote.label}\t{showCall(remote.path, remote.class, c)}\n`)
		if g.remote then g.server:fromClient(g.remote, g.cheater, table.unpack(values, 1, c.n)) end
		g.world:run(wait or WAIT)
		return values
	end

	-- noisy: changes by luck, never counted. moving: changes steadily (passive income).
	local noisy, moving = {}, {}
	local function diff(a, b, scanning)
		local up, down, other = {}, {}, {}
		local function put(list, k, x, y) table.insert(list, { key = k, was = x, now = y }) end
		for k in a do if b[k] == nil and not noisy[k] then put(down, k, a[k], "gone") end end
		for k, y in b do
			local x = a[k]
			if noisy[k] or x == y or (x ~= x and y ~= y) then continue end
			if type(y) == "number" and (x == nil or type(x) == "number") then
				if scanning and moving[k] and math.abs(y - (x or 0)) <= moving[k] * 1.5 then continue end
				if y ~= y or y > (x or 0) then put(up, k, x or 0, y) elseif y < (x or 0) then put(down, k, x or 0, y) end
			elseif x == true and y == false and k == "in the game" then put(down, k, x, y)
			else put(other, k, if x == nil then "nothing" else x, y) end
		end
		for _, l in { up, down, other } do table.sort(l, function(p, q) return p.key < q.key end) end
		return up, down, other
	end
	local function changes(...)
		local out = {}
		for _, l in { ... } do for _, c in l do table.insert(out, `{c.key}: {tostring(c.was)} -> {tostring(c.now)}`) end end
		return table.concat(out, ", ", 1, math.min(#out, 4)) .. if #out > 4 then `, and {#out - 4} more` else ""
	end
	-- One call in a fresh game, compared with the same game in which nobody cheats.
	local controls = {}
	local function try(remote, c, rich, times, gap)
		times = times or 1
		local id = `{seed} {rich} {times} {gap}`
		if not controls[id] then
			local g = setup(rich, remote)
			for _ = 1, times do g.world:run(gap or WAIT) end
			g.world:run(WAIT)
			controls[id] = { look(g, g.cheater), look(g, g.victim) }
		end
		local g, sent = setup(rich, remote), nil
		for _ = 1, times do sent = send(g, remote, c, gap) end
		g.world:run(WAIT)
		local r: any = { gone = {} }
		-- only what the client itself pointed at
		for i, name in g.gone do
			if name:find("^Players%.") or i.Name == "Cheater" or i.Name == "Victim" then continue end
			for _, v in sent do if typeof(v) == "table" and v == i then table.insert(r.gone, name) end end
		end
		r.up, r.down, r.other = diff(controls[id][1], look(g, g.cheater))
		r.vup, r.vdown, r.vother = diff(controls[id][2], look(g, g.victim))
		for k in g.world.unsupported do gaps[k] = true end
		return r
	end
	local function amountOf(list, key) for _, u in list do if u.key == key then return u.now - u.was end end return 0 end
	local function gain(r, key) return amountOf(r.up, key) end
	local function lost(r) local n = 0 for _, d in r.down do if type(d.now) == "number" and d.key ~= "Health" then n += d.was - d.now end end return n end
	local WHOLE = "Refuse anything that is not a whole number of at least 1: if type(n) ~= \"number\" or n < 1 or n % 1 ~= 0 then return end"

	-- Decide what one result means. Returns level, kind, sentence, fix, and maybe a clearer call.
	local function judge(remote, c, r, rich)
		local nums = numbersIn(c)
		local function chosen(value) for _, s in nums do if s.v == value then return true end end return false end
		for _, l in { r.up, r.down } do for _, u in l do
			if type(u.now) == "number" and (u.now ~= u.now or math.abs(u.now) == HUGE) then
				for _, s in nums do
					if s.v ~= s.v or math.abs(s.v) == HUGE then return "BAD", "nan", `{u.key} becomes {if u.now ~= u.now then "NaN (not a number)" else "infinite"}`, "Refuse numbers that are not finite: if n ~= n or math.abs(n) == math.huge then return end" end
				end
			end
		end end
		for _, d in r.vdown do
			if d.key == "in the game" then return "BAD", "kick", "a cheater can throw another player out of the game", "Check on the server that the sender is an admin (by UserId)." end
		end
		for _, d in r.vdown do
			if d.key == "Health" then continue end
			for _, s in nums do
				if s.v < 0 and #try(remote, with(c, s, 1), rich).vdown == 0 then
					return "BAD", "negative", `a negative number takes from another player ({changes(r.vdown)})`, WHOLE
				end
			end
			return "BAD", "steal", `another player loses something ({changes(r.vdown)})`, "Do not take from a player just because the client named them. Check on the server that this is allowed right now (they agreed, or are close enough)."
		end
		if #r.gone > 0 then return "BAD", "delete", `the cheater deletes {r.gone[1]}`, "Never call Destroy on an object the client sent without checking that it belongs to the player and is a kind they may remove." end
		for _, d in r.down do
			if type(d.now) == "number" and d.now < 0 and d.was >= 0 and (isMoney(d.key) or not chosen(d.now)) then return "BAD", "debt", `{d.key} goes below zero ({d.was} -> {d.now})`, "Check on the server that the player has enough before taking anything." end
		end
		-- money first: it shows best what went wrong
		local ups = {}
		for _, u in r.up do
			if u.key ~= "Health" and u.key ~= "WalkSpeed" and u.key ~= "MaxHealth" and math.abs(u.now) ~= HUGE and u.now == u.now then table.insert(ups, u) end
		end
		local function rank(k) return if isMoney(k) then 0 elseif k:match("^item ") then 2 else 1 end
		table.sort(ups, function(a, b) if rank(a.key) == rank(b.key) then return a.key < b.key end return rank(a.key) < rank(b.key) end)
		local maybe = nil
		local function check(...) maybe = maybe or table.pack(...) end
		for at = 1, math.min(#ups, 3) do
			local up = ups[at]
			for _, s in nums do
				if s.v < 0 and gain(try(remote, with(c, s, 1), rich), up.key) < gain(r, up.key) and (math.abs(s.v) == HUGE or gain(try(remote, with(c, s, -s.v), rich), up.key) < gain(r, up.key)) then
					return "BAD", "negative", `a negative number turns paying into earning ({changes({ up })})`, WHOLE
				end
			end
			for _, s in nums do
				local small, big = try(remote, with(c, s, 1), rich), try(remote, with(c, s, 7), rich)
				if gain(big, up.key) > gain(small, up.key) and lost(big) <= lost(small) then
					local seven = with(c, s, 7)
					local got = gain(big, up.key)
					local repeats = gain(try(remote, seven, rich, 3, 1), up.key) > got
					local noLimit = not noHuge and gain(try(remote, with(c, s, 987654), rich), up.key) >= 1e5
					if noLimit and (repeats or isMoney(up.key)) then
						return "BAD", "amount", `the client decides how much it gets (asking for 7 gives {got} {up.key}, and there is no limit)`, "Never take an amount or reward from the client. Let the server look it up or count it.", seven
					elseif repeats then
						check("CHECK", "amount", `asking for more gives more, again and again (7 gives {got} {up.key}). Is something used up that this test cannot see?`, "If nothing is used up, let the server decide the amount. If it is, a cheat-test.luau makes it visible.", seven)
					else
						check("CHECK", "sets", `the client chooses {up.key} (asking for 7 gives {got}, once)`, "Fine for a setting. If it has to be earned or bought, check that on the server.", seven)
					end
				end
				local free, dear = try(remote, with(c, s, 0), rich), big
				if gain(free, up.key) > 0 and gain(free, up.key) == gain(dear, up.key) and lost(free) < lost(dear) then
					return "BAD", "price", `the client decides the price ({up.key} for {lost(free)} instead of {lost(dear)})`, "Look the price up in a table on the server. Do not accept it from the client.", with(c, s, 0)
				end
			end
			if lost(r) == 0 and not maybe then
				local got = gain(try(remote, c, rich, 20, 0.05), up.key)
				if got >= 15 * gain(r, up.key) then
					check("CHECK", "spam", `free every time, with no limit: 20 calls in one second gave {got} {up.key}`, "If it is a reward or code, check on the server that it was earned and remember who already got it. If it is a click, add a cooldown on the server.")
				elseif up.key:match("^item ") then
					check("CHECK", "free", `gets something without paying ({changes({ up })}). Is it meant to be free?`, "If it costs something, check and take the price on the server.")
				end
			end
		end
		-- gifts that cost the sender nothing
		for _, u in r.vup do
			if u.key == "Health" or lost(r) > 0 then continue end
			for _, s in nums do
				if amountOf(try(remote, with(c, s, 7), rich).vup, u.key) > amountOf(try(remote, with(c, s, 1), rich).vup, u.key) then
					return "BAD", "give", `anyone can give another player as much as they like ({changes({ u })})`, "If this is an admin command, check the sender's UserId on the server. If it is a gift, take it from the sender."
				end
			end
			check("CHECK", "give", `gives another player something for free ({changes({ u })})`, "If this is an admin command, check the sender's UserId on the server.")
		end
		if maybe then return table.unpack(maybe, 1, maybe.n) end
		for _, l in { r.up, r.down } do for _, u in l do
			if (u.key == "WalkSpeed" or u.key == "MaxHealth") and chosen(u.now) then return "CHECK", "stats", `chooses its own {changes({ u })}`, "Let the server decide these values." end
		end end
		if #r.other > 0 and lost(r) == 0 and #r.up == 0 then
			if rich and #try(remote, c, false).other == 0 then return "CHECK", "sets", `sets {changes(r.other)}. It works only for a rich player, but takes no money`, "Take the price on the server at the same moment." end
			for i = 1, c.n do
				for _, o in r.other do
					if o.now == true or o.now == c[i] then return "CHECK", "sets", `sets {changes(r.other)} without paying. Is it meant to be free?`, "Fine for a setting. If it has to be bought or earned, check that on the server first." end
				end
			end
		end
		for _, d in r.vdown do
			if d.key == "Health" then return "CHECK", "hurt", `hurts another player ({changes(r.vdown)}) from 500 studs away`, "Check distance and a cooldown on the server, and use a damage number from the server." end
		end
		return nil
	end

	------------------------------------------------------------- go
	local first = setup(false)
	local remotes = {}
	for _, d in first.server.game:GetDescendants() do
		local class = d.ClassName
		if class == "RemoteEvent" or class == "UnreliableRemoteEvent" or class == "RemoteFunction" then
			if first.server:listens(d) and not d:IsDescendantOf(first.victim.inst) then
				local find, dup = locate(d)
				local path = d:GetFullName()
				table.insert(remotes, { path = path, label = path .. if dup then ` (#{dup})` else "", class = class, name = d.Name, find = find })
			end
		end
	end
	table.sort(remotes, function(a, b) return a.label < b.label end)
	local objects = {}
	for _, who in { "Victim", "Cheater" } do
		local function char(g) return (if who == "Victim" then g.victim else g.cheater).inst.Character end
		table.insert(objects, { label = `game.Players.{who}.Character`, get = char })
		table.insert(objects, { label = `game.Players.{who}.Character.Humanoid`, get = function(g) local c = char(g) return c and c:FindFirstChild("Humanoid") end })
		table.insert(objects, { label = `game.Players.{who}.Character.HumanoidRootPart`, get = function(g) local c = char(g) return c and c:FindFirstChild("HumanoidRootPart") end })
	end
	table.insert(objects, { label = "Vector3.new(0, 5, 0)", get = function() return World.point() end })
	table.insert(objects, { label = "CFrame.new(0, 5, 0)", get = function() return World.frame() end })
	local fromMap = 0
	for _, place in { "Workspace", "ReplicatedStorage" } do
		for _, d in first.server.service(place):GetChildren() do
			if d.Name ~= "Cheater" and d.Name ~= "Victim" and fromMap < 4 then fromMap += 1 table.insert(objects, { label = "game." .. d:GetFullName(), get = locate(d) }) end
		end
	end
	-- what changes without any cheating
	do
		local a, v = look(first, first.cheater), look(first, first.victim)
		for _ = 1, 8 do
			first.world:run(WAIT)
			local a2, v2 = look(first, first.cheater), look(first, first.victim)
			for _, pair in { { a, a2 }, { v, v2 } } do
				for _, l in { diff(pair[1], pair[2]) } do for _, c in l do if type(c.now) == "number" and type(c.was) == "number" then moving[c.key] = math.max(moving[c.key] or 0, math.abs(c.now - c.was)) elseif c.key ~= "in the game" then noisy[c.key] = true end end end
			end
			a, v = a2, v2
		end
	end
	-- a game with luck in it is judged with different luck too
	local lucky = false
	local function luck(spec) if spec.source and (spec.source:find("math.random", 1, true) or spec.source:find("Random.new", 1, true)) then lucky = true end for _, c in spec.children do luck(c) end end
	for _, s in tree do luck(s) end
	if lucky then
		local ends = {}
		for n = 1, 3 do
			seed = n
			local g = setup(false)
			g.world:run(WAIT * 4)
			ends[n] = { look(g, g.cheater), look(g, g.victim) }
		end
		seed = 1
		for n = 2, 3 do for i = 1, 2 do for _, l in { diff(ends[1][i], ends[n][i]) } do for _, c in l do if c.key ~= "in the game" then noisy[c.key] = true end end end end end
	end
	local own = 0
	for k in look(first, first.cheater) do if k ~= "in the game" and k ~= "Health" and k ~= "MaxHealth" and k ~= "WalkSpeed" then own += 1 end end

	print(`Cheat Forge attacks {args.game}{if cfgPath then " with " .. cfgPath else ""}\n`)
	if #startErrors > 0 then
		print("Errors before any attack (these parts of the game did not run, so they were not tested):")
		local seen = {}
		for _, e in startErrors do if not seen[e] then seen[e] = true print("  " .. e) end end
		print("")
	end
	if #remotes == 0 then print("No RemoteEvent or RemoteFunction with a server handler was found. Nothing was tested.") return 2 end
	if own == 0 then print("NOTE: found nothing that belongs to the player (no leaderstats, values, attributes or items),\nso gains cannot be seen. Write a cheat-test.luau with Get (see SKILL.md).\n") end

	local pool, bad, check, tested = words(tree), 0, 0, 0
	local crashes = {}
	for _, remote in remotes do
		if args.only and not listed(args.only, remote.label) then continue end
		if listed(args.skip, remote.label) then print(`  SKIPPED {remote.label}`) continue end
		tested += 1
		math.randomseed(7)
		controls = {}
		noHuge = listed(args.nohuge, remote.label)
		local found, order, crash, effects, unlucky = {}, {}, nil, 0, {}
		local n, fields = shape(tree, remote.name)
		local calls = plan(pool, objects, n, fields, tonumber(args.calls) or 400, noHuge)
		for _, rich in { false, true } do
			local g, used = setup(rich, remote), 0
			for _, c in calls do
				if used >= 40 or g.cheater.gone or g.victim.gone then g, used = setup(rich, remote), 0 end
				used += 1
				local a, v, e = look(g, g.cheater), look(g, g.victim), #g.world.errors
				g.gone = {}
				send(g, remote, c)
				if #g.world.errors > e and not crash then crash = { call = c, text = g.world.errors[#g.world.errors] } end
				local up, down, other = diff(a, look(g, g.cheater), true)
				local vup, vdown = diff(v, look(g, g.victim), true)
				if #up + #down + #other + #vup + #vdown == 0 and next(g.gone) == nil then continue end
				effects += 1
				used = 40 -- the game changed: continue in a fresh one
				local r = try(remote, c, rich)
				local level, kind = judge(remote, c, r, rich)
				if not level or found[kind] or (unlucky[kind] or 0) >= 4 then continue end
				-- leave out every value that is not needed for the trick
				local small = table.clone(c)
				for i = c.n, 1, -1 do
					if small[i] == nil or small[i] == "nil" then continue end
					local t = with(small, { at = i }, nil)
					local _, k = judge(remote, t, try(remote, t, rich), rich)
					if k == kind then small = t end
				end
				local l, _, text, fix, proof = judge(remote, small, try(remote, small, rich), rich)
				if not l then continue end
				if lucky then
					local same = true
					for other = 2, 7 do
						seed = other
						local _, k = judge(remote, small, try(remote, small, rich), rich)
						if k ~= kind then same = false break end
					end
					seed = 1
					if not same then unlucky[kind] = (unlucky[kind] or 0) + 1 continue end
				end
				found[kind] = { level = l, text = text, fix = fix, call = proof or small }
				table.insert(order, found[kind])
			end
			for k in g.world.unsupported do gaps[k] = true end
		end
		for _, rule in { { "price", { "negative", "spam", "free", "nan", "debt" } }, { "negative", { "debt", "nan", "spam", "free" } }, { "amount", { "spam", "nan", "debt", "sets" } }, { "give", { "nan" } }, { "steal", { "debt", "spam" } }, { "debt", { "nan" } } } do
			local kind, covers = rule[1], rule[2]
			if found[kind] then
				for _, k in covers do local i = found[k] and table.find(order, found[k]) if i then table.remove(order, i) end end
			end
		end
		table.sort(order, function(a, b) return a.level < b.level end)
		if #order == 0 then if effects > 0 then print(`  OK      {remote.label}: no cheat found in {#calls} different calls`)
			else print(`  NONE    {remote.label}: none of {#calls} different calls did anything we can see, so this one is not really tested`) end end
		for _, f in order do
			if f.level == "BAD" then bad += 1 else check += 1 end
			print(string.format("  %-7s %s: %s", f.level, remote.label, f.text))
			print("          Cheat: " .. showCall(remote.path, remote.class, f.call))
			print("          Fix: " .. f.fix)
		end
		if crash then table.insert(crashes, `{showCall(remote.path, remote.class, crash.call)}\n    {crash.text}`) end
	end
	if tested == 0 then print(`No remote matches "{args.only}".`) return 2 end
	print(`\n{bad} serious problem{if bad == 1 then "" else "s"}, {check} to check, in {tested} remote{if tested == 1 then "" else "s"}.`)
	if #crashes > 0 then
		print("\nStrange values cause a script error here. Usually harmless, but check types first (type(x) == \"number\"):")
		for _, c in crashes do print("  " .. c) end
	end
	if next(noisy) then print("Ignored, because it changes by luck:") for k in noisy do print("  " .. k) end end
	if next(gaps) then print("Used by the game but not pretended here, so parts may be untested:") for k in gaps do print("  " .. k) end end
	return if bad > 0 then 1 else 0
end

local ok, res = pcall(main)
if not ok then print("Cheat Forge stopped: " .. World.tidy(res)) end
process.exit(if ok then res else 2)

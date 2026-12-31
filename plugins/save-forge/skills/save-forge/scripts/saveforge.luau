-- Save Forge: run a game's own save script through the things that lose data.
--   lune run saveforge.luau <game> [--old <older version>] [--config save-test.luau] [--only word] [--verbose]
local process = require("@lune/process")
local fs = require("@lune/fs")
local rbx = require("@lune/roblox")
local World = require("./world")
local Source = require("./source")

local MIN = 60
local args = { only = nil :: string? }
do
	local i, a = 1, process.args
	while a[i] do
		if a[i] == "--" then -- separator from save.py
		elseif a[i] == "--verbose" then args.verbose = true
		elseif a[i]:sub(1, 2) == "--" then args[a[i]:sub(3)] = a[i + 1] i += 1
		else args.game = a[i] end
		i += 1
	end
end

local function main()
	if not args.game then error("usage: save.py test <place file, folder or script> [--old <older version>]", 0) end
	local tree = Source.load(args.game)
	local old = if args.old then Source.load(args.old) else nil
	local cfgPath = args.config
	if not cfgPath then
		local inside = if fs.isDir(args.game) then args.game .. "/save-test.luau" else "save-test.luau"
		for _, p in { inside, (args.game:gsub("\\", "/"):match("^(.*)/[^/]+$") or ".") .. "/save-test.luau" } do
			if fs.isFile(p) then cfgPath = p break end
		end
	end
	local cfg = if cfgPath then Source.config(cfgPath) else {}

	-- How to read and change the number we follow. Without a config file: the
	-- first number in the player's leaderstats.
	local function stat(player)
		local ls = player:FindFirstChild("leaderstats")
		for _, v in if ls then ls:GetChildren() else {} do
			if v:IsA("IntValue") or v:IsA("NumberValue") then return v end
		end
		return nil
	end
	local Get = cfg.Get or function(player) local v = stat(player) return if v then v.Value else nil end
	local Add = cfg.Add or function(player, n) stat(player).Value += n end

	local function ctx(server)
		return { game = server.game, shared = server.globals, require = function(path) return server:require(server:find(path)) end }
	end
	local world, count
	local function newServer(t)
		count += 1
		local s = world:server("Server " .. count, t or tree)
		s:start(if t and t == old then cfg.OldScripts or cfg.Scripts else cfg.Scripts)
		world:run(2)
		return s
	end
	local function get(who)
		local ok, v = who.server:call(function() return Get(who.inst, ctx(who.server)) end, 10)
		return if ok and type(v) == "number" then v else nil, v
	end
	local function earn(who, n)
		local ok, err = who.server:call(function() Add(who.inst, n, ctx(who.server)) end, 10)
		world:note(who.server, if ok then `player earns {n}` else `player could not earn anything ({World.tidy(err)})`)
		return ok
	end
	-- Join and wait until the data is there. Kicked players try again.
	-- `want`: a lower number may be a stand-in while a session lock runs out, so
	-- wait a while for it before believing the lower one.
	local function enter(server, id, limit, want)
		local start, last = world.now, nil
		repeat
			local who = server:join(id or 1)
			local tryUntil = world.now + 90
			while not who.gone and world.now < tryUntil do
				local v, raw = get(who)
				last = raw
				if v then
					local took = world.now - start
					world:run(15) -- a number that shows before loading is done settles
					if not who.gone then
						local now = get(who)
						if want and now and now < want then
							world:note(server, `player has {now}, waiting for more`)
							while not who.gone and now < want and world.now - start < 15 * MIN do
								world:run(10)
								now = get(who) or now
								took = world.now - start
							end
							if who.gone then break end
						end
						world:note(server, `player has {tostring(now)}`)
						return who, now, took
					end
				end
				world:run(1)
			end
			if not who.gone then server:leave(who) end
			world:run(10)
		until world.now - start > (limit or 45 * MIN)
		return nil, last, world.now - start
	end
	local function leave(who, wait) who.server:leave(who) world:run(wait or 30) end

	local function compare(want, got, what)
		if got == nil then return "LOCKED", "the player's data never loaded again" end
		if got < want then return "LOST", `should have {want}, has {got}{if what == "" then "" else ". " .. what}` end
		if got > want then return "DUPED", `should have {want}, has {got}` end
		return "OK", `kept {got}`
	end

	---------------------------------------------------------------- purchases
	local product = cfg.Product
	local function buy(who, receipt)
		if receipt.granted then return end
		local ok, res = who.server:call(function()
			local fn = who.server.service("MarketplaceService").ProcessReceipt
			if not fn then error("ProcessReceipt is not set", 0) end
			return fn({ PlayerId = who.inst.UserId, ProductId = product.Id, PurchaseId = receipt.id, CurrencySpent = 10, CurrencyType = rbx.Enum.CurrencyType.Robux, PlaceIdWherePurchased = 1 })
		end, 5 * MIN)
		receipt.granted = ok and tostring(res):match("PurchaseGranted") ~= nil
		world:note(who.server, `Robux purchase {receipt.id}: {if ok then tostring(res) else "error " .. World.tidy(res)}`)
	end

	---------------------------------------------------------------- the attacks
	local tests = {}
	local function test(name, fix, fn) table.insert(tests, { name = name, fix = fix, fn = fn }) end

	test("Leave and come back", "The basic save does not work.", function()
		local who, base = enter(newServer(), 1, 3 * MIN)
		if not who then return "BROKEN", `found no number to follow for the player ({World.tidy(base)})` end
		-- first without earning anything: does the number hold still?
		world:run(MIN)
		local idle = get(who)
		leave(who)
		local again, back = enter(newServer(), 1, 3 * MIN)
		if not again then return compare(0, nil, "") end
		if idle ~= base or (back and back > base) then
			return "BROKEN", `the number changes by itself (from {base} to {if idle ~= base then idle else back} without earning anything)`, "Follow a number that only changes when the player earns something, or switch off passive income and join bonuses in a copy."
		end
		earn(again, 100) world:run(MIN) leave(again)
		local _, got = enter(newServer(), 1, 3 * MIN)
		return compare(base + 100, got, "The progress was not saved.")
	end)
	test("Server shuts down with 10 players", "Save everyone in game:BindToClose, all at the same time (task.spawn), and wait until every save is done.", function()
		local s, all, base = newServer(), {}, 0
		for i = 1, 10 do table.insert(all, (s:join(i))) end
		world:run(30)
		base = get(all[1]) or 0
		for _, who in all do earn(who, 100) end
		world:run(MIN)
		s:shutdown(all)
		world.cut = world.log[#world.log] -- the interesting part ends here
		world:run(10)
		local s2, lost, status, text = newServer(), 0, "OK", "all 10 kept their progress"
		for i = 1, 10 do
			local _, got = enter(s2, i, nil, base + 100)
			local r, t = compare(base + 100, got, "")
			if r ~= "OK" then lost += 1 status, text = r, `{lost} of 10 players: {t}` end
		end
		return status, text
	end)
	test("Server crashes after 20 minutes", "Autosave every player every few minutes. If you use a session lock, let it expire.", function()
		local s = newServer()
		local who, base = enter(s)
		for _ = 1, 20 do earn(who, 10) world:run(MIN) end
		s:crash()
		local _, got, took = enter(newServer(), 1, nil, base + 140)
		if not got or (took > 15 * MIN and got >= base + 140) then return "LOCKED", `after the crash the player could not play for {math.floor(took / MIN)} minutes` end
		local minutes = math.ceil((base + 200 - got) / 10)
		if minutes > 6 then return "LOST", `the last {minutes} minutes of progress are gone` end
		if minutes < 0 then return "DUPED", `should have at most {base + 200}, has {got}` end
		return "OK", `lost {minutes} minute{if minutes == 1 then "" else "s"} of progress, could play again after {math.ceil(took)} s`
	end)
	test("Teleport to another server", "Use session locking (ProfileStore does this for you): the new server must wait until the old one has saved.", function()
		local who, base = enter(newServer())
		earn(who, 100) world:run(MIN)
		local s2 = newServer()
		who.server.writeDelay = 3
		who.server:leave(who)
		world:run(1)
		local again, v = enter(s2, 1, nil, base + 100)
		if not again then return compare(0, nil, "") end
		if v < base + 100 then world:note(s2, "the new server loaded OLD data") end
		earn(again, 50) world:run(MIN) leave(again)
		local _, got = enter(newServer(), 1, nil, base + 150)
		return compare(base + 150, got, "The two servers overwrote each other.")
	end)
	test("Goes to another server and back", "Load fresh data every time a player joins, and forget it when they leave.", function()
		local s1, s2 = newServer(), newServer()
		local who, base = enter(s1)
		earn(who, 100) world:run(MIN) leave(who)
		who = enter(s2, 1, nil, base + 100)
		if not who then return compare(0, nil, "") end
		earn(who, 50) world:run(MIN) leave(who)
		who = enter(s1, 1, nil, base + 150)
		if not who then return compare(0, nil, "") end
		world:run(MIN) leave(who)
		local _, got = enter(newServer(), 1, nil, base + 150)
		return compare(base + 150, got, "The first server used what it remembered from before.")
	end)
	test("DataStore is down for 6 minutes, later a crash", "Put the autosave in pcall: one error must not stop the autosave loop for good.", function()
		local s = newServer()
		local who, base = enter(s)
		for i = 1, 24 do
			if i == 3 then world.faults = { read = "fail", write = "fail" } elseif i == 9 then world.faults = {} end
			if who.gone then return "LOST", "the player was kicked in the middle of playing" end
			earn(who, 10) world:run(MIN)
		end
		s:crash()
		local _, got = enter(newServer(), 1, nil, base + 180)
		if not got then return compare(0, nil, "") end
		local minutes = math.ceil((base + 240 - got) / 10)
		if minutes > 6 then return "LOST", `the last {minutes} minutes of progress are gone` end
		return "OK", `lost {math.max(minutes, 0)} minutes of progress`
	end)
	test("DataStore is down while joining", "When loading fails, never fall back to default data. Retry, and if it still fails kick the player and do not save.", function()
		local who, base = enter(newServer())
		earn(who, 1000) leave(who)
		local s = newServer()
		world.faults = { read = "fail", write = "fail" }
		who = s:join(1)
		world:run(45)
		world.faults = {}
		world:run(20)
		if not who.gone then leave(who) end
		local _, got = enter(newServer(), 1, nil, base + 1000)
		if got and got > base + 1000 then return "DUPED", `should have {base + 1000}, has {got}` end
		return compare(base + 1000, got, "The old progress was overwritten.")
	end)
	test("Leaves before the data has loaded", "Remember which players finished loading, and only save those.", function()
		local who, base = enter(newServer())
		earn(who, 1000) leave(who)
		local s = newServer()
		world.latency = 5
		who = s:join(1)
		world:run(1)
		s:leave(who)
		world:run(30)
		world.latency = 0.15
		local _, got = enter(newServer(), 1, nil, base + 1000)
		return compare(base + 1000, got, "Empty data was saved over the old progress.")
	end)
	test("A save fails when leaving", "Put the save in pcall and keep trying for at least 10 seconds, waiting a little longer each time. (Here DataStores were down for 2 seconds.)", function()
		local who, base = enter(newServer())
		earn(who, 100) world:run(MIN)
		world.faults = { write = "fail" }
		world:at(world.now + 2, function() world.faults = {} end)
		leave(who, 60)
		local _, got = enter(newServer(), 1, nil, base + 100)
		return compare(base + 100, got, "One failed save was enough.")
	end)
	test("Saved, but Roblox reports an error", "Save the whole value, do not add to it: a repeated save must not count twice.", function()
		local who, base = enter(newServer())
		earn(who, 100) world:run(MIN)
		world.faults = { write = "lost reply" }
		world:at(world.now + 2, function() world.faults = {} end)
		leave(who, 60)
		local _, got = enter(newServer(), 1, nil, base + 100)
		return compare(base + 100, got, "")
	end)
	if old then
		test("Player from the old version joins the update", "Load old saves too: fill in what is missing and convert what you renamed.", function()
			local who, base = enter(newServer(old), 1, 3 * MIN)
			if not who then return "BROKEN", "the old version did not work here, so this was not tested" end
			earn(who, 100) world:run(MIN) leave(who)
			local new, got = enter(newServer(), 1, 5 * MIN)
			local r, t = compare(base + 100, got, "The update does not read old saves.")
			if r ~= "OK" then return r, t end
			leave(new)
			local _, later = enter(newServer(), 1, 5 * MIN)
			return compare(base + 100, later, "It was right at first, then lost at the next save.")
		end)
	end
	if product then
		local gives = product.Gives
		test("Buys with Robux, then the server crashes", "Save first, and only then return PurchaseGranted. Roblox does not send a granted purchase again.", function()
			local s = newServer()
			local who, base = enter(s)
			local r = { id = "P1" }
			buy(who, r)
			world:run(1)
			s:crash()
			local again = enter(newServer())
			if not again then return compare(0, nil, "") end
			buy(again, r)
			world:run(5)
			return compare(base + gives, (get(again)), "The player paid and got nothing.")
		end)
		test("Buys with Robux while DataStores are down", "Return NotProcessedYet when saving fails, and remember handled PurchaseIds in the player's data.", function()
			local who, base = enter(newServer())
			local r = { id = "P1" }
			world.faults = { read = "fail", write = "fail" }
			world:at(world.now + 20, function() world.faults = {} end)
			buy(who, r)
			world:run(30) leave(who)
			local again = enter(newServer())
			if not again then return compare(0, nil, "") end
			buy(again, r)
			world:run(MIN) leave(again)
			local _, got = enter(newServer())
			if not r.granted then return "LOST", "the purchase was never granted, not even after rejoining" end
			return compare(base + gives, got, "The player paid and got nothing.")
		end)
		test("Roblox sends the same purchase twice", "Remember handled PurchaseIds in the player's saved data and check them first.", function()
			local who, base = enter(newServer())
			buy(who, { id = "P1" })
			world:run(30) leave(who)
			local again = enter(newServer())
			if not again then return compare(0, nil, "") end
			buy(again, { id = "P1" })
			world:run(5)
			return compare(base + gives, (get(again)), "The player paid and got nothing.")
		end)
	end

	---------------------------------------------------------------- run and report
	local function timeline(w)
		local rows = {}
		for _, e in w.log do
			local last = rows[#rows]
			if last and last.text == e.text and last.server == e.server then last.times = (last.times or 1) + 1
			elseif args.verbose or not e.text:match("^print: ") then table.insert(rows, table.clone(e)) end
			if w.cut == e then break end
		end
		local from = if args.verbose then 1 else math.max(1, #rows - 15)
		if from > 1 then print(`          ... {from - 1} earlier lines (--verbose shows all)`) end
		for i = from, #rows do
			local e = rows[i]
			print(string.format("          %02d:%02d  %-9s %s", e.at // 60, e.at % 60, e.server, e.text .. if e.times then `  (x{e.times})` else ""))
		end
	end
	local failed, ran, gaps, busiest = 0, 0, {}, 0
	print(`Save Forge tests {args.game}{if cfgPath then " with " .. cfgPath else ""}\n`)
	for i, t in tests do
		if args.only and i > 1 and not t.name:lower():find(args.only:lower(), 1, true) then continue end
		world, count = World.new(), 0
		math.randomseed(1)
		local ok, status, text, fix = pcall(t.fn)
		if not ok then status, text = "BROKEN", `the test itself stopped: {World.tidy(status)}` end
		for k in world.unsupported do gaps[k] = true end
		-- busiest minute of requests on one server
		local first = {}
		for k, r in world.requests do
			local who = r.server.name .. r.kind
			local list = first[who] or {}
			first[who] = list
			table.insert(list, r.at)
			local n = 0
			for j = #list, 1, -1 do if list[j] > r.at - 60 then n += 1 else break end end
			if n > busiest and count > 0 and not t.name:find("10 players") then busiest = n end
		end
		ran += 1
		print(string.format("  %-7s %s: %s", status, t.name, text))
		if status ~= "OK" then
			failed += 1
			print("          Fix: " .. (fix or t.fix))
			timeline(world)
		elseif args.verbose then timeline(world) end
		if i == 1 then
			local seen, shown = {}, 0
			for _, e in world.errors do
				if not seen[e] and shown < 6 then seen[e] = true shown += 1 print("          script error: " .. e) end
			end
			if status ~= "OK" then
				print("\nStopped here, because every other test builds on this one. Nothing else was checked.")
				print("If the game does save, the number being followed is probably the wrong one: write a save-test.luau (see SKILL.md).")
				if next(gaps) then print("Used by the game but not pretended here:") for k in gaps do print("  " .. k) end end
				return 2
			end
		end
	end
	if args.only and ran == 1 then print(`No test has "{args.only}" in its name.`) return 2 end
	if busiest > 70 then
		failed += 1
		print(`  BUSY    Too many DataStore requests: {busiest} of one kind in one minute for one player. Roblox allows about 60 + 10 per player, then saves get delayed or dropped.`)
		print("          Fix: save every few minutes and when leaving, not on every change.")
	end
	print(if failed == 0 then `\nAll {ran} tests passed.` else `\n{failed} problem{if failed == 1 then "" else "s"} found in {ran} tests.`)
	if next(gaps) then print("Used by the game but not pretended here, so not tested:") for k in gaps do print("  " .. k) end end
	if not old then print("Not tested: saves from an older version of your game. Add --old <older place file>.") end
	if not product then print("Not tested: Robux purchases. Add Product to save-test.luau.") end
	return if failed == 0 then 0 else 1
end

local ok, res = pcall(main)
if not ok then print("Save Forge stopped: " .. tostring(res)) end
process.exit(if ok then res else 2)

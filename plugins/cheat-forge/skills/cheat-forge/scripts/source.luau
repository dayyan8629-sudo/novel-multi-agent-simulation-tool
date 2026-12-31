-- Reads a game into a plain tree: a .rbxl/.rbxlx/.rbxm place file, a Rojo project,
-- a folder of .luau files, or one script.
local fs = require("@lune/fs")
local rbx = require("@lune/roblox")
local serde = require("@lune/serde")
local luau = require("@lune/luau")

local KEEP = { Folder = true, Configuration = true, IntValue = true, NumberValue = true, StringValue = true, BoolValue = true, ObjectValue = true, RemoteEvent = true, UnreliableRemoteEvent = true, RemoteFunction = true, BindableEvent = true, BindableFunction = true, Script = true, ModuleScript = true, LocalScript = true, Tool = true, Accessory = true, Model = true }
local PARTS = { Part = true, MeshPart = true, UnionOperation = true, WedgePart = true }
local keepParts = true
local SERVICES = { "ServerScriptService", "ServerStorage", "ReplicatedStorage", "ReplicatedFirst", "StarterGui", "StarterPlayer", "StarterPack", "Workspace" }
local HAS_VALUE = { IntValue = true, NumberValue = true, StringValue = true, BoolValue = true }

local function fromInstance(inst)
	local kids = {}
	for _, c in inst:GetChildren() do
		local k = fromInstance(c)
		if k then table.insert(kids, k) end
	end
	local class = inst.ClassName
	local part = keepParts and PARTS[class]
	if not KEEP[class] and not part and #kids == 0 then return nil end
	local spec = { name = inst.Name, class = class, children = kids, attrs = inst:GetAttributes(), tags = inst:GetTags() }
	if part then
		spec.props = {}
		for _, p in { "CFrame", "Position", "Size", "Anchored", "CanCollide", "Transparency", "Color" } do
			local ok, v = pcall(function() return (inst :: any)[p] end)
			if ok then spec.props[p] = v end
		end
	end
	if class:find("Script") then
		spec.source = inst.Source
		local ok, off = pcall(function() return inst.Disabled end)
		spec.disabled = ok and off == true
	end
	if HAS_VALUE[class] then spec.value = inst.Value end
	return spec
end

local fromPath
local function fill(spec, dir)
	local names = fs.readDir(dir)
	table.sort(names)
	for _, n in names do
		if n:match("^init%.") or n:sub(1, 1) == "." or n == "node_modules" then continue end
		local c = fromPath(dir .. "/" .. n, nil)
		if c then table.insert(spec.children, c) end
	end
end
function fromPath(path, name)
	local file = path:match("([^/]+)/*$")
	if fs.isDir(path) then
		local spec = { name = name or file, class = "Folder", children = {} }
		for suffix, class in { [".server"] = "Script", [".client"] = "LocalScript", [""] = "ModuleScript" } do
			for _, ext in { ".luau", ".lua" } do
				if fs.isFile(`{path}/init{suffix}{ext}`) then spec.class, spec.source = class, fs.readFile(`{path}/init{suffix}{ext}`) end
			end
		end
		fill(spec, path)
		return spec
	end
	local base = file:match("^(.*)%.luau?$")
	if base then
		local class = "ModuleScript"
		if base:match("%.server$") then base, class = base:sub(1, -8), "Script" elseif base:match("%.client$") then base, class = base:sub(1, -8), "LocalScript" end
		return { name = name or base, class = class, source = fs.readFile(path), children = {} }
	end
	base = file:match("^(.*)%.json$")
	if base and not base:match("%.project$") and not base:match("%.meta$") then
		return { name = name or base, class = "ModuleScript", source = `return game:GetService("HttpService"):JSONDecode([==[{fs.readFile(path)}]==])`, children = {} }
	end
	if file:match("%.rbxmx?$") then
		local list = {}
		for _, i in rbx.deserializeModel(fs.readFile(path)) do local s = fromInstance(i) if s then table.insert(list, s) end end
		if #list == 1 then list[1].name = name or file:match("^(.*)%.rbxmx?$") return list[1] end
		return { name = name or file, class = "Folder", children = list }
	end
	return nil
end

local function fromProject(dir, node, name)
	local spec = { name = name, class = "Folder", children = {} }
	local p = node["$path"]
	if type(p) == "table" then p = p.optional end
	if p and (fs.isDir(dir .. "/" .. p) or fs.isFile(dir .. "/" .. p)) then spec = fromPath(dir .. "/" .. p, name) or spec end
	if node["$className"] and not spec.source then spec.class = node["$className"] end
	for k, v in node do
		if k:sub(1, 1) ~= "$" and type(v) == "table" then table.insert(spec.children, fromProject(dir, v, k)) end
	end
	return spec
end

local Source = {}

function Source.load(path)
	path = path:gsub("\\", "/")
	if #path > 1 then path = path:gsub("/+$", "") end
	if not fs.isFile(path) and not fs.isDir(path) then error(`cannot find {path}`, 0) end
	if path:match("%.rbxlx?$") then
		local tree, game = {}, rbx.deserializePlace(fs.readFile(path))
		for _, s in game:GetChildren() do
			if table.find(SERVICES, s.ClassName) then
				-- parts of a big map only cost time
				keepParts = s.ClassName ~= "Workspace" or #s:GetDescendants() < 5000
				local spec = { name = s.ClassName, class = s.ClassName, children = {} }
				for _, c in s:GetChildren() do local k = fromInstance(c) if k then table.insert(spec.children, k) end end
				table.insert(tree, spec)
			end
		end
		return tree
	end
	local project = if fs.isDir(path) then path .. "/default.project.json" elseif path:match("%.project%.json$") then path else nil
	if project and fs.isFile(project) then
		local dir = project:match("^(.*)/[^/]+$") or "."
		local root = serde.decode("json", fs.readFile(project)).tree
		return fromProject(dir, root, "Game").children
	end
	if fs.isFile(path) then
		local s = fromPath(path, nil) or error(`{path} is not a script or place file`, 0)
		s.class = "Script"
		return { { name = "ServerScriptService", class = "ServerScriptService", children = { s } } }
	end
	-- A plain folder: sub-folders named like services go there, the rest is server code.
	local whole, tree = fromPath(path, nil), {}
	local rest = { name = "ServerScriptService", class = "ServerScriptService", children = {} }
	for _, c in whole.children do
		if c.name == "ServerScriptService" then for _, k in c.children do table.insert(rest.children, k) end
		elseif table.find(SERVICES, c.name) then table.insert(tree, c)
		elseif c.name ~= "save-test" then table.insert(rest.children, c) end
	end
	table.insert(tree, rest)
	return tree
end

function Source.config(path)
	local ok, res = pcall(function() return luau.load(fs.readFile(path), { debugName = path })() end)
	if not ok or type(res) ~= "table" then error(`{path} has a problem: {tostring(res)}`, 0) end
	return res
end

return Source

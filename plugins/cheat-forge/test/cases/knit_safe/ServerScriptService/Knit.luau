local Knit, services = {}, {}
local RS = game:GetService("ReplicatedStorage")
function Knit.CreateSignal() return "SIGNAL" end
function Knit.CreateService(def) services[def.Name] = def def.Client = def.Client or {} def.Client.Server = def return def end
function Knit.Start()
	local root = Instance.new("Folder") root.Name = "Services"
	for name, s in services do
		local f = Instance.new("Folder") f.Name = name f.Parent = root
		local rf = Instance.new("Folder") rf.Name = "RF" rf.Parent = f
		for k, fn in s.Client do
			if type(fn) == "function" then
				local r = Instance.new("RemoteFunction") r.Name = k r.Parent = rf
				r.OnServerInvoke = function(player, ...) return fn(s.Client, player, ...) end
			end
		end
		if s.KnitInit then s:KnitInit() end
	end
	for _, s in services do if s.KnitStart then task.spawn(s.KnitStart, s) end end
	root.Parent = RS
end
return Knit

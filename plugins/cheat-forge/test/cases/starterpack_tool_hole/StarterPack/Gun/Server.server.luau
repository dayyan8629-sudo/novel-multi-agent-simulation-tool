local r = Instance.new("RemoteEvent") r.Name = "Shoot" r.Parent = script.Parent
r.OnServerEvent:Connect(function(player, target, dmg) target.Character.Humanoid:TakeDamage(dmg) end)

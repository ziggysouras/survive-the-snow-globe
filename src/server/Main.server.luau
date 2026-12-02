--!strict
-- Server boot. Requires every ModuleScript in Services, calls Init() on all, then Start() on all.
-- Init: set up state, connect nothing that depends on other services.
-- Start: connect events, start loops. Services may require each other freely.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
Remotes.Setup()

local servicesFolder = script.Parent:WaitForChild("Services")
local services: { { name: string, mod: any } } = {}

for _, child in servicesFolder:GetChildren() do
	if child:IsA("ModuleScript") then
		local ok, mod = pcall(require, child)
		if ok then
			table.insert(services, { name = child.Name, mod = mod })
		else
			warn(`[Snow Globe] failed to load {child.Name}: {mod}`)
		end
	end
end

for _, s in services do
	if type(s.mod.Init) == "function" then
		local ok, err = pcall(s.mod.Init)
		if not ok then
			warn(`[Snow Globe] {s.name}.Init failed: {err}`)
		end
	end
end

for _, s in services do
	if type(s.mod.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(s.mod.Start)
			if not ok then
				warn(`[Snow Globe] {s.name}.Start failed: {err}`)
			end
		end)
	end
end

print(`[Snow Globe] server booted with {#services} services`)

--!strict
-- Client boot. Requires every ModuleScript in Controllers, calls Init() then Start().
-- All UI is built in code (UI/ modules) so it lives in files and syncs through Rojo.

local controllersFolder = script.Parent:WaitForChild("Controllers")
local controllers: { { name: string, mod: any } } = {}

for _, child in controllersFolder:GetChildren() do
	if child:IsA("ModuleScript") then
		local ok, mod = pcall(require, child)
		if ok then
			table.insert(controllers, { name = child.Name, mod = mod })
		else
			warn(`[Snow Globe] failed to load {child.Name}: {mod}`)
		end
	end
end

for _, c in controllers do
	if type(c.mod.Init) == "function" then
		local ok, err = pcall(c.mod.Init)
		if not ok then
			warn(`[Snow Globe] {c.name}.Init failed: {err}`)
		end
	end
end

for _, c in controllers do
	if type(c.mod.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(c.mod.Start)
			if not ok then
				warn(`[Snow Globe] {c.name}.Start failed: {err}`)
			end
		end)
	end
end

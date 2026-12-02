--!strict
-- OWNER: data/money thread. Client mirror of the player's data. Read-only on the client.
-- Use: DataController.Get(key), DataController.OnChanged(key, fn). Session keys are "Session.<Key>".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DataController = {}

local values: { [string]: any } = {}
local listeners: { [string]: { (any) -> () } } = {}

local function set(key: string, value: any)
	values[key] = value
	for _, fn in listeners[key] or {} do
		task.spawn(fn, value)
	end
end

function DataController.Init() end

function DataController.Start()
	Remotes.Event(Remotes.Events.DataChanged).OnClientEvent:Connect(set)
	-- Poll until the server has loaded the profile.
	task.spawn(function()
		for _ = 1, 60 do
			local data, session = Remotes.Function(Remotes.Functions.GetData):InvokeServer()
			if data then
				for k, v in data do
					set(k, v)
				end
				for k, v in session or {} do
					set("Session." .. k, v)
				end
				return
			end
			task.wait(0.5)
		end
	end)
end

function DataController.Get(key: string): any
	return values[key]
end

function DataController.OnChanged(key: string, fn: (any) -> ()): () -> ()
	listeners[key] = listeners[key] or {}
	table.insert(listeners[key], fn)
	if values[key] ~= nil then
		task.spawn(fn, values[key])
	end
	return function()
		local list = listeners[key]
		local i = table.find(list, fn)
		if i then
			table.remove(list, i)
		end
	end
end

return DataController

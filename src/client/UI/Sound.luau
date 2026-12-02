--!strict
-- OWNER: ui thread. Sound hooks for UI. UI code only calls Sound.Play(name); it never plays audio itself.
-- The fx thread's SoundController plays the real sounds:
--   local UISound = require(script.Parent.Parent.UI.Sound)
--   UISound.Connect(function(name, extra) ... end)
-- `extra` is the tier id for "Reveal" and "Banner", nil otherwise.

local Sound = {}

Sound.Names = table.freeze({
	Click = "Click", -- any button press
	Hover = "Hover", -- mouse over a button (PC only)
	Error = "Error", -- pressed a disabled button / can't afford
	Open = "Open", -- panel opens
	Close = "Close", -- panel closes
	Buy = "Buy", -- upgrade or area bought
	Sell = "Sell", -- sell pressed
	Coins = "Coins", -- coin counter goes up
	Tick = "Tick", -- countdown second (Warning)
	Shout = "Shout", -- big centre text (SHAKE!, HOLD ON!, TREASURE RAIN!)
	Hold = "Hold", -- you grabbed a hold spot
	Toast = "Toast", -- small message
	Banner = "Banner", -- rare-find banner (extra = tierId)
	Reveal = "Reveal", -- Gift reveal (extra = tierId)
	GiftReady = "GiftReady", -- the OPEN GIFT button appears
})

local listeners: { (string, any) -> () } = {}

function Sound.Play(name: string, extra: any?)
	for _, fn in listeners do
		task.spawn(fn, name, extra)
	end
end

function Sound.Connect(fn: (string, any) -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local i = table.find(listeners, fn)
		if i then
			table.remove(listeners, i)
		end
	end
end

return Sound

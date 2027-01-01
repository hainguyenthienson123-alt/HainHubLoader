--=====================================================================================
--  HAIN HUB LOADER
--
--  One line for every game. It looks at the game you are in and runs the right script:
--
--      loadstring(game:HttpGet("LOADER LINK?v=" .. os.time()))()
--
--  New game: add one line to GAMES. Id is the GameId (universe), not the PlaceId, so lobbies,
--  missions, raids and the Steel Block Run world all count as the same game.
--  Link is the raw gist link without a commit hash, so an edited gist reaches everyone.
--
--  Junkie keys: fill in JUNKIE and put a game's public script token in its Script. That game then
--  asks for a Junkie key and runs the script from Junkie. With Script empty it runs from Link.
--=====================================================================================

local GIST = "https://gist.githubusercontent.com/hainguyenthienson123-alt/"

-- from the Junkie dashboard: the exact service and provider names, and "Copy user ID" under your account
local JUNKIE = { Service = "hain", UserId = "1257354", Provider = "hain" }
local DISCORD = "https://discord.gg/2md822Bkvz"
local FILE_KEY = "hain_hub_junkie_key.txt"

local GAMES = {
	{ Name = "Flip for Profit",            Id = 10778051662, Script = "967153a1d8eb27d9760fb2212c4c0d1b94a5f0e184aa891d4e5e21ece5d30beb", Link = GIST .. "93c6fd84cf0dc107d56d248fc0935f89/raw/hain_hub-flipforprofit.lua" },
	{ Name = "Demonology",                 Id = 6170143659,  Script = "e0b3dd1dabd52f53c20defb4787612c721da3538ca5df1b97ddba9ce56e16654", Link = GIST .. "9148bcef48c33f5b2a492971b1b77f18/raw" },
	{ Name = "Stand Out / Steel Block Run", Id = 8172250815, Script = "d3763ed0182694a27c8d2a44a37c221df00730643916677d7a1088f3ed7a0fe8", Link = GIST .. "b1bae41253d762f6f6dfb117fd0f824c/raw/hain_hub-standout" },
	{ Name = "Operation Z-Day",            Id = 10774046818, Script = "b2f8325d5216ac4650774d9c405ce1e7d5092a1562ae62582895dd7d6756588c", Link = GIST .. "b920613108de95a3472e01a570b78a74/raw/hain_hub-operationzday" },
	{ Name = "Giant Battles",              Id = 5062884018,  Script = "02785e08887a4b063916f69819cb084773c8e9d6bebcdfaf895b30a3539f51a2", Link = GIST .. "cf4a77b1ec00d226c70059b96321ee22/raw/hain_hub-giantbattles" },
}

-- problems go to the console and to a small message on screen (phone players have no console)
local function Say(text)
	warn("[Hain Hub] " .. text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Hain Hub", Text = text, Duration = 10 })
	end)
end

-- game:HttpGet first, the executor's own request function when that is missing or fails
local function Fetch(link)
	local why = "this executor cannot download"

	local found, get = pcall(function() return game.HttpGet end)
	if found and type(get) == "function" then
		local ok, body = pcall(get, game, link)
		if ok and type(body) == "string" and #body > 0 then return body end
		why = ok and "empty answer" or tostring(body)
	end

	local send = request or http_request
		or (type(syn) == "table" and syn.request)
		or (type(http) == "table" and http.request)
		or (type(fluxus) == "table" and fluxus.request)
	if type(send) == "function" then
		local ok, res = pcall(send, { Url = link, Method = "GET" })
		if ok and type(res) == "table" then
			local code, body = res.StatusCode or res.Status, res.Body
			if type(body) == "string" and #body > 0 and (type(code) ~= "number" or (code >= 200 and code < 300)) then
				return body
			end
			why = "HTTP " .. tostring(code)
		else
			why = ok and "no answer" or tostring(res)
		end
	end

	return nil, why
end

if not game:IsLoaded() then game.Loaded:Wait() end

local entry
for _, one in ipairs(GAMES) do
	if one.Id == game.GameId then entry = one break end
end
if not entry then
	return Say("No script for this game yet (GameId " .. tostring(game.GameId) .. ")")
end

-- the script from the gist, for games that are not on Junkie yet
local function RunLink()
	-- the ?v= part stops executors from running an old saved copy
	local body, why = Fetch(entry.Link .. "?v=" .. tostring(os.time()))
	if not body then
		return Say("Could not download " .. entry.Name .. ": " .. tostring(why))
	end
	if body:sub(1, 4) == "404:" then
		return Say(entry.Name .. " is not online right now")
	end
	local run, err = loadstring(body, "=Hain Hub | " .. entry.Name)
	if not run then
		return Say("Could not start " .. entry.Name .. ": " .. tostring(err))
	end
	return run()
end
if entry.Script == "" or JUNKIE.Service == "" or JUNKIE.UserId == "" then return RunLink() end

---------------------------------------------------------------- Junkie key
local env = (getgenv and getgenv()) or _G
local this = {}
env.__HAIN_LOADER = this -- started again while the window is open: the new one takes over

local sdk, sdkWhy = Fetch("https://jnkie.com/sdk/library.lua")
local open = sdk and loadstring(sdk, "=Junkie")
local ready, Junkie = pcall(function() return open() end)
if not ready or type(Junkie) ~= "table" then
	return Say("Could not reach the key service: " .. tostring(sdkWhy or Junkie))
end
Junkie.service, Junkie.identifier, Junkie.provider = JUNKIE.Service, JUNKIE.UserId, JUNKIE.Provider

local REASONS = {
	KEY_INVALID = "Wrong key. Copy the whole key again",
	KEY_EXPIRED = "This key has run out. Get a new one",
	KEY_INVALIDATED = "This key no longer works. Get a new one",
	ALREADY_USED = "This key was already used. Get a new one",
	HWID_MISMATCH = "This key is for another device. Ask in our Discord",
	HWID_BANNED = "This device is blocked",
	SERVICE_MISMATCH = "This key is not for Hain Hub",
	PREMIUM_REQUIRED = "This needs a premium key",
	TIER_MINIMUM_NOT_SATISFIED = "This needs a premium key",
	DISCORD_REDEEM_REQUIRED = "Redeem the key in our Discord first",
	["http 429"] = "Too many tries. Wait a moment",
}
-- true when the key is good, otherwise false and what to tell the player
local function Check(key)
	local ok, res = pcall(Junkie.check_key, key)
	if not ok or type(res) ~= "table" then return false, "Could not reach the key service. Try again" end
	if not res.valid then
		return false, REASONS[res.error] or "Key not accepted (" .. tostring(res.error) .. ")"
	end
	-- while the service is keyless any text passes: that one is not worth keeping
	if not res.is_keyless then pcall(writefile, FILE_KEY, key) end
	return true
end
local function Trim(text) return type(text) == "string" and text:match("^%s*(.-)%s*$") or "" end

local function Window(message) -- yields; the key, or nil when the window is closed
	local rgb = Color3.fromRGB
	local bg, card, field, line = rgb(12, 12, 14), rgb(24, 24, 28), rgb(35, 35, 40), rgb(66, 66, 74)
	local good, bad, white, dim, dark = rgb(140, 226, 172), rgb(255, 96, 108), rgb(244, 244, 247), rgb(152, 152, 160), rgb(16, 16, 18)
	local function make(class, parent, props, round)
		local i = Instance.new(class)
		if class == "Frame" or class:find("Text") then i.BorderSizePixel = 0 end
		if class:find("Text") then i.Font, i.TextSize, i.TextColor3 = Enum.Font.GothamMedium, 13, white end
		for k, v in pairs(props) do i[k] = v end
		if round then make("UICorner", i, { CornerRadius = UDim.new(0, round) }) end
		i.Parent = parent
		return i
	end
	local function edge(i) return make("UIStroke", i, { Color = line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
	local gui = make("ScreenGui", gethui and gethui() or game:GetService("CoreGui"), { Name = game:GetService("HttpService"):GenerateGUID(false), ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10002 })
	local win = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(340, 300), BackgroundColor3 = bg, Active = true }, 14)
	edge(win)
	make("UIDragDetector", win, {})
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	make("UIScale", win, { Scale = math.clamp(math.min(view.X / 380, view.Y / 340), 0.6, 1) })
	local function text(y, s, props)
		local l = make("TextLabel", win, { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 18), Text = s, TextXAlignment = Enum.TextXAlignment.Left })
		for k, v in pairs(props or {}) do l[k] = v end
		return l
	end
	make("TextLabel", win, { Position = UDim2.fromOffset(20, 16), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = white, Text = "H", TextColor3 = dark, TextSize = 21, Font = Enum.Font.GothamBlack }, 10)
	text(16, "Hain Hub", { Font = Enum.Font.GothamBold, TextSize = 18, Position = UDim2.fromOffset(68, 16), Size = UDim2.new(1, -120, 0, 22) })
	text(37, entry.Name, { TextColor3 = dim, TextSize = 12, Position = UDim2.fromOffset(68, 37), Size = UDim2.new(1, -120, 0, 18) })
	local close = make("TextButton", win, { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = card, Text = "X", TextColor3 = dim }, 14)

	text(68, "1.  Get a key")
	local get = make("TextButton", win, { Name = "GetKey", Position = UDim2.fromOffset(20, 90), Size = UDim2.new(0.5, -24, 0, 32), BackgroundColor3 = field, Text = "Get key" }, 8)
	edge(get)
	local discord = make("TextButton", win, { Name = "Discord", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 90), Size = UDim2.new(0.5, -24, 0, 32), BackgroundColor3 = field, Text = "Discord" }, 8)
	edge(discord)
	local shown = make("TextBox", win, { Name = "Link", Position = UDim2.fromOffset(20, 128), Size = UDim2.new(1, -40, 0, 26), BackgroundColor3 = card, Text = "", PlaceholderText = "The link shows up here", PlaceholderColor3 = dim, TextColor3 = dim, TextSize = 11, TextEditable = false, ClearTextOnFocus = false, ClipsDescendants = true }, 8)
	text(166, "2.  Enter the key")
	local box = make("TextBox", win, { Name = "Key", Position = UDim2.fromOffset(20, 188), Size = UDim2.new(1, -40, 0, 32), BackgroundColor3 = card, Text = "", PlaceholderText = "Key", PlaceholderColor3 = dim, ClearTextOnFocus = false, ClipsDescendants = true }, 8)
	local rim = edge(box)
	-- Modal frees the mouse in first person
	local enter = make("TextButton", win, { Name = "Enter", Position = UDim2.fromOffset(20, 230), Size = UDim2.new(1, -40, 0, 34), BackgroundColor3 = white, TextColor3 = dark, Text = "Log in", Font = Enum.Font.GothamBold, Modal = true }, 8)
	local note = text(272, "", { Name = "Note", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center })
	local function say(s, color) note.Text, note.TextColor3 = s, color end
	if message then say(message, bad) end

	local result, done, busy
	local function offer(link)
		shown.Text = link
		local put = setclipboard or toclipboard
		local copied = put and pcall(put, link)
		say(copied and "Link copied, paste it in your browser" or "Select the link and copy it by hand", copied and good or dim)
	end
	local function try()
		if busy or done then return end
		local key = Trim(box.Text)
		if key == "" then return say("Type the key first", dim) end
		busy = true
		say("Checking...", dim)
		local ok, why = Check(key)
		if ok then
			rim.Color = good
			say("Welcome! Loading...", good)
			task.wait(0.4)
			result, done = key, true
		else
			rim.Color = bad
			say(why, bad)
			task.wait(1)
		end
		busy = false
	end
	enter.Activated:Connect(try)
	box.FocusLost:Connect(function(pressed) if pressed then try() end end)
	box:GetPropertyChangedSignal("Text"):Connect(function() if not done then rim.Color = line end end)
	get.Activated:Connect(function()
		if busy or done then return end
		busy = true
		say("Making your link...", dim)
		local ok, link, err = pcall(Junkie.get_key_link)
		if ok and type(link) == "string" then
			offer(link)
		elseif ok and err == "RATE_LIMITTED" then
			say("Too many tries. Wait a moment", bad)
		else
			warn("[Hain Hub] no key link: " .. tostring(err or link))
			say("No link right now. Try again or ask in our Discord", bad)
		end
		busy = false
	end)
	discord.Activated:Connect(function() if not (busy or done) then offer(DISCORD) end end)
	close.Activated:Connect(function() done = true end)
	while not done and env.__HAIN_LOADER == this do task.wait(0.05) end
	gui:Destroy()
	return result
end

-- a key set above the loader line counts first (script_key too), then the one from last time
local key, problem
local tried = { [""] = true }
local found, saved = pcall(readfile, FILE_KEY)
for _, one in ipairs({ Trim(env.SCRIPT_KEY), Trim(env.script_key), found and Trim(saved) or "" }) do
	if not tried[one] and not key then
		tried[one] = true
		local ok, why = Check(one)
		if ok then key = one else problem = why end
	end
end
if env.__HAIN_LOADER ~= this then return end
key = key or Window(problem)
if not key or env.__HAIN_LOADER ~= this then return end
env.__HAIN_LOADER = nil

env.SCRIPT_KEY = key
Junkie.script_id = entry.Script
local ok, err = pcall(Junkie.load_script)
if not ok then Say("Could not start " .. entry.Name .. ": " .. tostring(err)) end

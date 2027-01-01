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
--=====================================================================================

local GIST = "https://gist.githubusercontent.com/hainguyenthienson123-alt/"

local GAMES = {
	{ Name = "Flip for Profit",            Id = 10778051662, Link = GIST .. "93c6fd84cf0dc107d56d248fc0935f89/raw/hain_hub-flipforprofit.lua" },
	{ Name = "Demonology",                 Id = 6170143659,  Link = GIST .. "9148bcef48c33f5b2a492971b1b77f18/raw" },
	{ Name = "Shinobi Origins",            Id = 10773435967, Link = GIST .. "0c973f327a8290b3fa40542c2d9ec2fe/raw/hain_hub-shinobiorigin" },
	{ Name = "Stand Out / Steel Block Run", Id = 8172250815, Link = GIST .. "b1bae41253d762f6f6dfb117fd0f824c/raw/hain_hub-standout" },
	{ Name = "Operation Z-Day",            Id = 10774046818, Link = GIST .. "b920613108de95a3472e01a570b78a74/raw/hain_hub-operationzday" },
	{ Name = "Giant Battles",              Id = 5062884018,  Link = GIST .. "cf4a77b1ec00d226c70059b96321ee22/raw/hain_hub-giantbattles" },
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

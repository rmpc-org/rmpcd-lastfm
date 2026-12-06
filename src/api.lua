local first_tag = require("src.util").first_tag

local LASTFM_API_URL = "https://ws.audioscrobbler.com/2.0/"
local LASTFM_AUTH_URL = "https://www.last.fm/api/auth/?api_key=%api&token=%token"
local HTTP_TIMEOUT_MS = 15 * 1000

-- https://www.last.fm/api/errorcodes
local LASTFM_INVALID_PARAMETERS = 6
local LASTFM_INVALID_SESSION_KEY = 9

---@alias ScrobbleResult
---| "sent"
---| "rejected"
---| "failed"

---@class LastFmApi
---@field api_key string
---@field shared_secret string
---@field session_key string|nil nil until the user is logged in
---@field api_url string
---@field auth_url_template string|nil
local Api = {}
Api.__index = Api

---@param api_key string
---@param shared_secret string
---@param api_url string?
---@param auth_url_tpl string?
---@return LastFmApi
function Api.new(api_key, shared_secret, api_url, auth_url_tpl)
	return setmetatable({
		api_key = api_key,
		shared_secret = shared_secret,
		api_url = api_url or LASTFM_API_URL,
		auth_url_template = (api_url == nil) and LASTFM_AUTH_URL or auth_url_tpl,
	}, Api)
end

local function lastfm_api_sig(params, shared_secret)
	local keys = {}
	for k, _ in pairs(params) do
		if k ~= "format" and k ~= "callback" then
			table.insert(keys, k)
		end
	end
	table.sort(keys)

	local base = ""
	for _, k in ipairs(keys) do
		base = base .. k .. params[k]
	end
	base = base .. shared_secret

	return util.md5(base)
end

---@param resp HttpResponse
---@return { error: integer, message: string }|nil
local function lastfm_error(resp)
	if resp.body == nil or resp.json == nil then
		return nil
	end

	local ok, body = pcall(resp.json, resp)
	if ok and type(body) == "table" and body.error ~= nil then
		return body
	end
	return nil
end

---@param resp HttpResponse
---@return string
local function describe_failure(resp)
	local err = lastfm_error(resp)
	if err ~= nil then
		return "Last.fm error " .. tostring(err.error) .. ": " .. tostring(err.message)
	end
	return resp.error or ("HTTP " .. tostring(resp.code))
end

---@param resp HttpResponse
---@return string|nil reason nil when Last.fm kept the scrobble, or its answer is not the documented shape
local function ignored_reason(resp)
	local ok, code, text = pcall(function()
		local scrobbles = resp:json().scrobbles
		if tonumber(scrobbles["@attr"].ignored) == 0 then
			return nil
		end
		local message = scrobbles.scrobble.ignoredMessage
		return message.code, message["#text"]
	end)
	if not ok or code == nil then
		return nil
	end
	if text == nil or text == "" then
		return "code " .. tostring(code)
	end
	return tostring(text) .. " (code " .. tostring(code) .. ")"
end

---@param ms integer
---@return integer
local function ms_to_secs(ms)
	return math.floor(ms / 1000)
end

---@return string|nil token
function Api:get_token()
	local response = http.get(self.api_url, {
		params = {
			method = "auth.getToken",
			api_key = self.api_key,
			format = "json",
		},
		timeout_ms = HTTP_TIMEOUT_MS,
	})

	if response.code ~= 200 then
		log.error("Failed to get Last.fm auth token: " .. describe_failure(response))
		return nil
	end

	local token = response:json().token
	if token == nil then
		log.error("Last.fm sent no auth token")
	end
	return token
end

---@param token string
---@return string|nil url Where the user allows rmpcd to access their account
function Api:auth_url(token)
	if self.auth_url_template ~= nil then
		return (
			self.auth_url_template
				:gsub("%%api", function()
					return self.api_key
				end)
				:gsub("%%token", function()
					return token
				end)
		)
	else
		return nil
	end
end

---@param token string
---@return string|nil session_key nil until the user allowed access in the browser
function Api:get_session_key(token)
	local params = {
		api_key = self.api_key,
		method = "auth.getSession",
		token = token,
		format = "json",
	}

	params.api_sig = lastfm_api_sig(params, self.shared_secret)

	local session_response = http.get(self.api_url, {
		params = params,
		timeout_ms = HTTP_TIMEOUT_MS,
	})

	if session_response.code == 200 then
		return session_response:json().session.key
	end

	return nil
end

---@param listen Listen
function Api:update_now_playing(listen)
	local song = listen.song
	if not listen:has_required_tags() then
		log.warn("Not sending now playing for " .. song.file .. ", it has no artist or title tag")
		return
	end

	local params = {
		method = "track.updateNowPlaying",
		api_key = self.api_key,
		sk = self.session_key,
		format = "json",
		track = first_tag(song.title),
		artist = first_tag(song.artist),
		album = first_tag(song.album),
		albumArtist = first_tag(song.album_artist),
		mbid = first_tag(song.musicbrainz_track_id),
	}

	local duration_seconds = ms_to_secs(song.duration)
	if duration_seconds > 0 then
		params.duration = tostring(duration_seconds)
	end

	params.api_sig = lastfm_api_sig(params, self.shared_secret)

	local resp = http.post(self.api_url, {
		form = params,
		timeout_ms = HTTP_TIMEOUT_MS,
	})

	if resp.code ~= 200 then
		log.error("Last.fm updateNowPlaying failed: " .. describe_failure(resp))
	end
end

---@param song Song
---@param timestamp integer When the song started playing
---@return ScrobbleResult
function Api:scrobble(song, timestamp)
	local params = {
		method = "track.scrobble",
		api_key = self.api_key,
		sk = self.session_key,
		["timestamp[0]"] = tostring(timestamp),
		format = "json",
		["artist[0]"] = first_tag(song.artist),
		["album[0]"] = first_tag(song.album),
		["track[0]"] = first_tag(song.title),
		["albumArtist[0]"] = first_tag(song.album_artist),
		["mbid[0]"] = first_tag(song.musicbrainz_track_id),
	}

	params.api_sig = lastfm_api_sig(params, self.shared_secret)

	local resp = http.post(self.api_url, {
		form = params,
		timeout_ms = HTTP_TIMEOUT_MS,
	})

	local err = lastfm_error(resp)
	if resp.code == 200 and err == nil then
		log.debug("Last.fm scrobble response: " .. tostring(resp.body))
		local ignored = ignored_reason(resp)
		if ignored ~= nil then
			log.warn("Last.fm ignored the scrobble of " .. song.file .. ", dropping it: " .. ignored)
			return "rejected"
		end
		log.info("Scrobbled: " .. song.file)
		return "sent"
	end

	if err ~= nil and err.error == LASTFM_INVALID_PARAMETERS then
		log.warn("Last.fm rejected the scrobble of " .. song.file .. ", dropping it: " .. describe_failure(resp))
		return "rejected"
	end

	log.error("Last.fm scrobble failed: " .. describe_failure(resp))
	if err ~= nil and err.error == LASTFM_INVALID_SESSION_KEY then
		log.error("Last.fm no longer accepts the saved session key, delete it and restart rmpcd to log in again")
	end
	return "failed"
end

return Api

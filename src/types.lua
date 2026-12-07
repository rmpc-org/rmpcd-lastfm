---@meta
---@module "rmpcd.lastfm"

---@class LastFmArgs
---@field api_key string For now you are required to create your own LastFM api key because of their insane API design https://www.last.fm/api/account/create
---@field shared_secret string For now you are required to create your own LastFM secret because of their insane API design https://www.last.fm/api/account/create
---@field update_now_playing? boolean Whether to update the now playing status on song change
---@field enabled? boolean Whether to enable scrobbling on startup
---@field api_url? string Alternate API url to use instead of LastFM
---@field auth_url? string Alternate url for browser authentication instead of LastFM, use when setting an alternate API url
---@field session_key_path? string Where to cache the Last.fm session key. Defaults to "$HOME/.local/share/rmpcd/lastfm-session-key"

---@class LastFmPlugin: RmpcdPlugin<LastFmArgs>
---@field enabled boolean
---@field api LastFmApi
---@field scrobble_queue Deque<{ song: Song, timestamp: integer }>
---@field listen Listen | nil
---@field playback_state PlaybackState | nil Kept in sync with state_change events, nil until known
---@field update_now_playing boolean

---@alias LastFmPluginHandle RmpcdPluginHandle<LastFmArgs>

local M = {}
return M

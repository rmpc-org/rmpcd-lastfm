Scrobble to last.fm.

## Installation

You need your own Last.fm API account. Go to <https://www.last.fm/api/account/create>, create an API
account and then put the `API key` and `Shared secret` into your `init.lua`.

```lua
---@type LastFmPluginHandle
local lastfm = rmpcd.install({ url = "https://github.com/rmpc-org/rmpcd-lastfm.git" })
lastfm:setup({
	api_key = "<your api key>",
	shared_secret = "<your shared secret>",
})
```

You are inside a full lua runtime here, so if you don't want to hardcode these here you can for
example read them from disk.

The plugin will open Last.fm in your browser on the first start, you have to authorize the plugin
for the application you created. It uses `xdg-open` to open the browser. The link is also in rmpcd's
log in case `xdg-open` is not installed on your machine. The plugin waits 10 minutes for you to
allow access, after that restart rmpcd to get a new link.

## Configuration

`api_key` and `shared_secret` are required, everything else is optional. The values below are the
defaults.

```lua
---@type LastFmPluginHandle
local lastfm = rmpcd.install({ url = "https://github.com/rmpc-org/rmpcd-lastfm.git" })
lastfm:setup({
	api_key = "<your api key>",
	shared_secret = "<your shared secret>",
	-- Send the current song to Last.fm as "now playing"
	update_now_playing = true,
	-- Whether scrobbling is on when rmpcd starts, can be changed at runtime, see below
	enabled = true,
	-- Where the session key is saved after you log in
	session_key_path = os.getenv("HOME") .. "/.local/share/rmpcd/lastfm-session-key",
})
```

Song scrobbles only when either 4 minutes or over half of it was listened to. If the song is shorter
than 30 seconds it will not be scrobbled. These are Last.fm's requirements.

## Runtime control

Scrobbling can be turned on and off without restarting rmpcd by sending a message to the
`rmpcd.lastfm` channel, for example with rmpc:

```sh
rmpc sendmessage rmpcd.lastfm disable
rmpc sendmessage rmpcd.lastfm enable
rmpc sendmessage rmpcd.lastfm toggle
```

## Other services

### libre.fm

Get an API key [here](https://libre.fm/api-keys.php), and put the API key and the shared secret into your `init.lua`.

```lua
---@type LastFmPluginHandle
local lastfm = rmpcd.install({ url = "https://github.com/rmpc-org/rmpcd-lastfm.git" })
lastfm:setup({
	api_key = "<your api key>",
	shared_secret = "<your shared secret>",
	api_url = "https://libre.fm/2.0/",
	auth_url = "https://libre.fm/api/auth/?api_key=%api&token=%token",
})
```

Authorize the plugin in the browser for the API key you created.

### teal.fm's piper

[teal.fm's piper](https://github.com/teal-fm/piper) has a last.fm compatible API that can be scrobbled to directly.

Create an API key on your piper instance, and put it into your `init.lua`.

piper does not require browser authorization, so `auth_url` isn't set.

```lua
---@type LastFmPluginHandle
local lastfm = rmpcd.install({ url = "https://github.com/rmpc-org/rmpcd-lastfm.git" })
lastfm:setup({
	api_key = "<piper api key>",
	shared_secret = "<piper api key>",
	api_url = "https://piper.example.com/2.0/",
})
```

### Other

For a service not listed here, get an API key and a shared secret and put them in your `init.lua`.

Set `api_url` to the service's equivalent to Last.fm's `https://ws.audioscrobbler.com/2.0/`.

If the service requires additional browser authentication set `auth_url` to the url used for authentication, with the templates `%api` and `%token` for the API key and the token respectively.

Adjust this snippet as needed.

```lua
---@type LastFmPluginHandle
local lastfm = rmpcd.install({ url = "https://github.com/rmpc-org/rmpcd-lastfm.git" })
lastfm:setup({
	api_key = "<your api key>",
	shared_secret = "<your shared secret>",
	api_url = "https://example.com/2.0/",
	auth_url = "https://example.com/api/auth/?api_key=%api&token=%token",
})
```

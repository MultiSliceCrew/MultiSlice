# MultiSlice Online Server

The MultiSlice online server, built as a plugin on top of the [network](https://github.com/MultiSliceCrew/network) server. It speaks WebSocket, so it works behind reverse proxies and Cloudflare with `wss://`.

Features:

- Rooms with codes, passwords, private rooms, 2 to 8 players and quick join
- Spectators who watch a room without taking a seat
- Chat with history and commands (`/help`, `/who`, `/ping`, `/kick`, `/host`, `/lock`, `/unlock`, `/private`, `/public`, `/autostart`, `/max`, `/watch`, `/play`)
- Host tools: kick (the player can't come back to that room), give host, change room settings, auto start when everyone is ready
- Song checks: players report if they have the chosen song before the match starts
- Synced start: everyone loads the song, then the server says go at the same time
- Live scores and final ranking
- Reconnect: a player who loses connection keeps their place for `GRACE_MS` and comes back with their session
- Everyone's ping is shared with the room
- LAN discovery over UDP, so the game can find servers on the same network
- MultiSlice accounts: optional sign up and log in that reserve the name and keep matches, wins and best scores, kept in Upstash Redis
- List of everyone online with their room and ping
- JSON status at `GET /health` and `GET /rooms` on the same port

## Running

```sh
cd server
npm install
node index.js
```

`npm install` gets the network server. Inside the game folder, after `hxpkg install`, the server also finds it in `.haxelib/network`, and `NETWORK_SERVER=/path/to/network/server/src/server.js` points it somewhere else.

In the game, open **Online** in the main menu. Pick a public server, type the address in **Server** or use **Find LAN**, pick a name and press **Connect**. The address can be `host`, `host:port`, `ws://host:port/` or `wss://host/`. With **Auto connect** on, the game connects to the last server by itself when there is internet, and reconnects after a drop.

| Variable | Default | Description |
| --- | --- | --- |
| `HOST` | `0.0.0.0` | Address to bind |
| `PORT` | `7777` | WebSocket and HTTP port |
| `NETWORK_PATH` | `/` | WebSocket path |
| `DISCOVERY_PORT` | `7778` | UDP port for LAN discovery, `0` turns it off |
| `SERVER_NAME` | `MultiSlice Server` | Name shown in the game |
| `MAX_CLIENTS` | `256` | Connected players at once |
| `MAX_PLAYERS` | `4` | Default players per room |
| `MAX_PLAYERS_LIMIT` | `8` | Most players a room can have |
| `MAX_SPECTATORS` | `8` | Most spectators a room can have |
| `MAX_ROOMS` | `64` | Open rooms at once |
| `HEARTBEAT_MS` | `5000` | Ping interval |
| `TIMEOUT_MS` | `30000` | Drop connections silent for this long |
| `GRACE_MS` | `60000` | How long a dropped player keeps their place |
| `LOAD_TIMEOUT_MS` | `20000` | Longest wait for everyone to load a song |
| `GO_DELAY_MS` | `1500` | Delay between "go" and the countdown |
| `MOTD` | `Welcome to MultiSlice Online!` | Message shown after connecting |
| `ORIGINS` | any | Comma separated list of allowed web origins |
| `UPSTASH_REDIS_REST_URL` | | Upstash Redis REST URL, where accounts are kept |
| `UPSTASH_REDIS_REST_TOKEN` | | Upstash Redis REST token |
| `DISCORD_CLIENT_ID` | MultiSlice's app | Discord app used by **Login With Discord** |
| `DISCORD_CLIENT_SECRET` | | Client secret of that app. Not needed when **Public Client** is on in the app's OAuth2 page |
| `SESSION_SECRET` | the client secret | Signs the logins, so they still work after a restart |
| `PUBLIC_URL` | `RENDER_EXTERNAL_URL` | Address of this server, used for the Discord redirect |
| `ACCOUNTS_FILE` | `data/accounts.json` | Accounts file when Upstash is not set (off on cloud hosts) |

Run `npm test` for a quick end-to-end check.

## Public server

The server runs on free hosts that support WebSockets. LAN discovery turns itself off on Render, Fly.io, Railway, Koyeb, Heroku and Cloud Run.

### Render

1. Push the repository to GitHub.
2. On [Render](https://render.com), choose **New > Blueprint** and pick the repository. `render.yaml` in the repository root creates the `multislice-online` web service from this folder.
3. When it is live, the address is `wss://multislice-online.onrender.com/` (with your service name).

Free Render services sleep after 15 minutes without traffic and take up to a minute to wake. The game waits up to 60 seconds when it checks a public server, so the first connection still works.

### Fly.io

```sh
cd server
fly launch --no-deploy --copy-config
fly deploy
```

The address is `wss://<app>.fly.dev/`. Machines stop when nobody is connected and start again on the next connection.

### Docker, Railway, Koyeb and others

`Dockerfile` builds a small image that listens on `PORT` (7777 by default). Hosts that use a `Procfile` run `node index.js`. Set `SERVER_NAME` and `MOTD` to change what players see.

### Accounts

Accounts need a database that survives restarts, since free hosts wipe their files. Create a free Redis database on [Upstash](https://upstash.com), open its **REST API** section and copy `UPSTASH_REDIS_REST_URL` and `UPSTASH_REDIS_REST_TOKEN` into the service's environment variables (on Render: **Environment**). Without them the server keeps accounts in memory and loses them on restart. Passwords are stored as scrypt hashes and log ins use tokens that last 60 days.

### Login With Discord

The game saves the progress of each player to their Discord account through this server.

1. In the [Discord Developer Portal](https://discord.com/developers/applications), open the app, go to **OAuth2** and add `https://<your server>/community/auth/callback` to **Redirects**.
2. Copy the **Client Secret** into `DISCORD_CLIENT_SECRET` on the server, or turn on **Public Client** in the same page.
3. Set the Upstash variables above. Without them the saves are lost when the server restarts, and the game warns about it.

`GET /community/info` shows if the login is ready (`browserLogin`) and if the saves are kept (`persistent`).

Render only deploys new commits by itself when the repository is connected through Render's GitHub app. With a public repository added by its address, use **Manual Deploy > Deploy latest commit** after changing this folder.

### Listing the server in the game

The game reads public servers from `server/servers.json` in this repository (downloaded at runtime from the `dev` branch), from `data/online/servers.json` in the game assets and mods, and from the last list it downloaded when offline. Add the address after deploying:

```json
{
  "servers": [
    { "name": "MultiSlice Official", "url": "wss://multislice-online.onrender.com/", "region": "US", "official": true }
  ]
}
```

Entries can use `url` or `host` and `port`. The game checks every server, shows its ping and players, and uses the best one when no address was typed yet.

## Protocol (version 3)

WebSocket, one JSON object per text frame, with the type in `t`. The base messages (hello, rooms, chat, kick, host, spectators, sessions, pings) are the network protocol; `hello` must carry `game: "multislice"` and `protocol: 3`. The game adds these:

### Client to server

| Type | Fields |
| --- | --- |
| `ms_ready` | `ready` |
| `ms_song_status` | `song`, `has` |
| `ms_select_song` | `song`, `title`, `difficulty`, `variation` (host) |
| `ms_settings` | `name`, `password`, `private`, `maxPlayers`, `autoStart` (host) |
| `ms_start` | (host) |
| `ms_loaded` | `matchId` |
| `ms_score` / `ms_finish` | `score`, `accuracy`, `misses`, `combo` |
| `ms_register` | `name`, `password` |
| `ms_login` | `name` and `password`, or `token` |
| `ms_logout` | |
| `ms_password` | `old`, `password` |
| `ms_profile` | `name` (yours when empty) |
| `players` | `limit` (network message, everyone online with `account`, `wins`, `matches` and `state`) |

### Server to client

| Type | Fields |
| --- | --- |
| `ms_room` | `room` with `players[]` and `spectators[]` (`ready`, `connected`, `hasSong`, `loaded`, `ping`, scores) |
| `ms_start` | `matchId`, `song`, `title`, `difficulty`, `variation` |
| `ms_go` | `matchId`, `delay`, `at` (server time) |
| `ms_score` | `id`, `score`, `accuracy`, `misses`, `combo`, `finished` |
| `ms_results` | `matchId`, `song`, `ranking[]` |
| `ms_account` | `account` (`name`, `created`, `matches`, `wins`, `bestScore`, `totalScore`, `bestAccuracy`), `token` |
| `ms_stats` | `account` after a match |
| `ms_logged_out` / `ms_password_ok` | |
| `ms_profile` | `name`, `profile` |

LAN discovery: send the text `MULTISLICE_DISCOVER` over UDP to `DISCOVERY_PORT` (broadcast works) and the server answers with its info and port as JSON.

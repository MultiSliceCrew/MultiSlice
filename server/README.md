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
- JSON status at `GET /health` and `GET /rooms` on the same port

## Running

```sh
cd server
npm install
node index.js
```

`npm install` gets the network server. Inside the game folder, after `hmm install`, the server also finds it in `.haxelib/network`, and `NETWORK_SERVER=/path/to/network/server/src/server.js` points it somewhere else.

In the game, open **Online** in the main menu. Type the address or press **Find Servers on this Network**, pick a name and press **Connect**. The address can be `host`, `host:port`, `ws://host:port/` or `wss://host/`. With **Connect automatically** on, the game connects to the last server by itself when there is internet, and reconnects after a drop.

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

Run `npm test` for a quick end-to-end check.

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

### Server to client

| Type | Fields |
| --- | --- |
| `ms_room` | `room` with `players[]` and `spectators[]` (`ready`, `connected`, `hasSong`, `loaded`, `ping`, scores) |
| `ms_start` | `matchId`, `song`, `title`, `difficulty`, `variation` |
| `ms_go` | `matchId`, `delay`, `at` (server time) |
| `ms_score` | `id`, `score`, `accuracy`, `misses`, `combo`, `finished` |
| `ms_results` | `matchId`, `song`, `ranking[]` |

LAN discovery: send the text `MULTISLICE_DISCOVER` over UDP to `DISCOVERY_PORT` (broadcast works) and the server answers with its info and port as JSON.

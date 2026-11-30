# MultiSlice Online Server

A small Node.js server for MultiSlice online matches. It has no dependencies.

Features:

- Rooms with codes, passwords, private rooms, 2 to 8 players and quick join
- Chat with commands (`/help`, `/who`, `/ping`, `/kick`, `/host`, `/lock`, `/unlock`, `/private`, `/public`, `/autostart`, `/max`)
- Host tools: kick, give host, change room settings, auto start when everyone is ready
- Song checks: players report if they have the chosen song before the match starts
- Synced start: everyone loads the song, then the server says go at the same time
- Live scores and final ranking
- Reconnect: a player who loses connection keeps their place for `GRACE_MS` and comes back with a session token
- LAN discovery over UDP, so the game can find servers on the same network
- Optional JSON status page

## Running

```sh
cd server
node index.js
```

In the game, open **Online** in the main menu. Type the address or press **Find Servers on this Network**, pick a name and press **Connect**. With **Connect automatically** on, the game connects to the last server by itself when there is internet, and reconnects after a drop.

| Variable | Default | Description |
| --- | --- | --- |
| `HOST` | `0.0.0.0` | Address to bind |
| `PORT` | `7777` | TCP port for the game |
| `DISCOVERY_PORT` | `7778` | UDP port for LAN discovery, `0` turns it off |
| `STATUS_PORT` | `0` | HTTP port for the status page (`/` and `/rooms`), `0` turns it off |
| `SERVER_NAME` | `MultiSlice Server` | Name shown in the game |
| `MAX_CLIENTS` | `256` | Connected players at once |
| `MAX_PLAYERS` | `4` | Default players per room |
| `MAX_PLAYERS_LIMIT` | `8` | Most players a room can have |
| `MAX_ROOMS` | `64` | Open rooms at once |
| `HEARTBEAT_MS` | `5000` | Ping interval |
| `TIMEOUT_MS` | `30000` | Drop connections silent for this long |
| `GRACE_MS` | `60000` | How long a dropped player keeps their place |
| `LOAD_TIMEOUT_MS` | `20000` | Longest wait for everyone to load a song |
| `GO_DELAY_MS` | `1500` | Delay between "go" and the countdown |
| `MOTD` | `Welcome to MultiSlice Online!` | Message shown after connecting |

Run `npm test` for a quick end-to-end check.

## Protocol (version 2)

TCP, one JSON object per line (UTF-8, `\n` terminated). Every message has a `type`.

### Client to server

| Type | Fields |
| --- | --- |
| `hello` | `name`, `protocol` (2), `token` (to resume a session) |
| `set_name` | `name` |
| `server_info` | |
| `list_rooms` | |
| `create_room` | `name`, `password`, `private`, `maxPlayers`, `autoStart` |
| `join_room` | `code`, `password` |
| `quick_join` | |
| `leave_room` | |
| `chat` | `text` (starting with `/` runs a command) |
| `ready` | `ready` |
| `song_status` | `song`, `has` |
| `select_song` | `song`, `title`, `difficulty`, `variation` (host) |
| `room_settings` | `name`, `password`, `private`, `maxPlayers`, `autoStart` (host) |
| `kick` / `transfer_host` | `id` (host) |
| `start` | (host) |
| `loaded` | `matchId` |
| `score` / `finish` | `score`, `accuracy`, `misses`, `combo` |
| `bye` | ends the session for good |
| `ping` / `pong` | `t` |

### Server to client

| Type | Fields |
| --- | --- |
| `welcome` | `id`, `name`, `token`, `resumed`, `server`, `version`, `motd`, `maxPlayers`, `maxPlayersLimit`, `graceMs` |
| `rooms` | `rooms[]`, `online` |
| `room` | `room` with `players[]` (`connected`, `hasSong`, `loaded`, `ping`, scores) |
| `left` | `reason` |
| `kicked` | `room` |
| `chat` | `from`, `id`, `text`, `system`, `time` |
| `start` | `matchId`, `song`, `title`, `difficulty`, `variation` |
| `go` | `matchId`, `delay` |
| `score` | `id`, `score`, `accuracy`, `misses`, `combo`, `finished` |
| `results` | `matchId`, `song`, `ranking[]` |
| `server_info` | `name`, `version`, `players`, `rooms`, `matches`, `uptime` |
| `error` | `code`, `message` |
| `ping` / `pong` | `t` |

LAN discovery: send the text `MULTISLICE_DISCOVER` over UDP to `DISCOVERY_PORT` (broadcast works) and the server answers with its info and TCP port as JSON.

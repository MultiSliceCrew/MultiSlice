# MultiSlice Online Server

A small Node.js server for MultiSlice online matches: rooms, chat, ready checks, song selection and live score relay. It has no dependencies.

## Running

```sh
cd server
node index.js
```

The server listens on port `7777` by default. In the game, open **Online** in the main menu, type the server address and port, pick a name and press **Connect**.

| Variable | Default | Description |
| --- | --- | --- |
| `HOST` | `0.0.0.0` | Address to bind |
| `PORT` | `7777` | TCP port |
| `MAX_CLIENTS` | `256` | Connected players at once |
| `MAX_PLAYERS` | `4` | Players per room |
| `MAX_ROOMS` | `64` | Open rooms at once |
| `HEARTBEAT_MS` | `15000` | Ping interval |
| `TIMEOUT_MS` | `45000` | Drop clients silent for this long |
| `MOTD` | `Welcome to MultiSlice Online!` | Message shown after connecting |

Run `npm test` for a quick end-to-end check.

## Protocol

TCP, one JSON object per line (UTF-8, `\n` terminated). Every message has a `type`.

### Client to server

| Type | Fields |
| --- | --- |
| `hello` | `name`, `protocol` (1) |
| `set_name` | `name` |
| `list_rooms` | |
| `create_room` | `name` |
| `join_room` | `code` |
| `leave_room` | |
| `chat` | `text` |
| `ready` | `ready` |
| `select_song` | `song`, `title`, `difficulty`, `variation` (host only) |
| `start` | (host only, everyone else must be ready) |
| `score` | `score`, `accuracy`, `misses`, `combo` |
| `finish` | `score`, `accuracy`, `misses` |
| `ping` / `pong` | `t` |

### Server to client

| Type | Fields |
| --- | --- |
| `welcome` | `id`, `name`, `motd`, `maxPlayers` |
| `rooms` | `rooms[]`: `code`, `name`, `players`, `maxPlayers`, `state`, `song` |
| `room` | `room`: `code`, `name`, `state`, `hostId`, `song`, `players[]` |
| `left` | |
| `chat` | `from`, `id`, `text`, `system` |
| `start` | `song`, `title`, `difficulty`, `variation` |
| `score` | `id`, `score`, `accuracy`, `misses`, `combo`, `finished` |
| `results` | `ranking[]`: `place`, `id`, `name`, `score`, `accuracy`, `misses` |
| `error` | `message` |
| `ping` / `pong` | `t` |

When every player in a match sends `finish` (or leaves), the server sends `results` and the room goes back to the lobby.

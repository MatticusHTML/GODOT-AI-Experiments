# Matticus HQ Godot game servers

Online play with friends by **room code**, for any Godot 4.8 game in this repo.
One player presses Host and gets a 5-letter code (like `K7QPM`). Friends type
the code and they're in. No port forwarding, no IP addresses, no plugin.

- Live server: `wss://matticus-hq-godot-game-servers.<your-subdomain>.workers.dev` (see `DEFAULT_URL` in the addon)
- Cloudflare Worker name: `matticus-hq-godot-game-servers`

## How it works

```
 Host's Godot  ──WebSocket──┐
 Dan's Godot   ──WebSocket──┼──  Cloudflare Worker  ──  one "room" (Durable Object) per code
 Cameron's     ──WebSocket──┘
```

1. **Host** connects to `/host`. The Worker picks a free code and makes a room
   for it. The host is player 1, the "server" in Godot terms, same as ENet.
2. **Friends** connect to `/join/CODE`. The room gives each one a Godot peer id
   and tells everyone who joined or left.
3. **Game packets** (RPCs, MultiplayerSynchronizer, MultiplayerSpawner) go
   through the room, which passes them to the right player. Any player can
   talk to any other.
4. When the host quits, the room closes and everyone else is told why.

The Godot side is one file, `Lobby Test/addons/room_relay/room_relay_peer.gd`
(`RoomRelayPeer`). It plugs into Godot's normal high-level multiplayer, so game
code is written exactly as it would be for ENet.

## Adding it to a game

1. Copy the `Lobby Test/addons/room_relay` folder into the game's `addons/`.
2. Where the game used `ENetMultiplayerPeer`, do this instead:

```gdscript
# Host
var peer := RoomRelayPeer.new()
peer.room_created.connect(func(code): $CodeLabel.text = code)
peer.room_error.connect(func(msg): $Status.text = msg)
peer.host_room()
multiplayer.multiplayer_peer = peer

# Join
var peer := RoomRelayPeer.new()
peer.room_joined.connect(func(code): $Status.text = "Joined " + code)
peer.room_error.connect(func(msg): $Status.text = msg)
peer.join_room($CodeEdit.text)
multiplayer.multiplayer_peer = peer
```

Everything after that (`@rpc`, `multiplayer.peer_connected`, spawners,
synchronizers) is unchanged. Keep regular position updates to around 20 a
second per player; that is smooth and stays well inside the free tier.

## Costs and limits (Cloudflare Workers Free plan, checked Dec 2026)

| What | Free allowance | What uses it |
| --- | --- | --- |
| Worker requests | 100,000 a day | one per player joining |
| Durable Object requests | 100,000 a day | game messages *sent to* the room, billed 20 messages = 1 request |
| Durable Object time | 13,000 GB-s a day | about 28 hours of an active room a day |

Three players at 20 updates a second is about 11,000 requests an hour, so
roughly **9 hours of play a day for free**. Idle rooms sleep and cost nothing.
If a limit is ever hit, new messages fail until midnight UTC; nothing is
charged unless the account is moved to Workers Paid ($5 a month, which raises
all of these a lot). There is no card on the free plan, so there are no surprise bills.

Each room holds up to 8 players. Packets up to 64 KB.

## Files

- `src/index.js` - the Worker (lobby, room codes, relay)
- `wrangler.jsonc` - Cloudflare config (no secrets; none are needed)
- `Lobby Test/` - tiny Godot project: host, join, move squares with arrow keys
- `run_local_test.ps1` - starts a host + 2 joiners headless and checks they all talk

## Commands

```powershell
cd "Game Servers"
npx wrangler login                          # once per PC
npx wrangler deploy                         # publish changes
npx wrangler dev                            # run it locally on ws://127.0.0.1:8787
.\run_local_test.ps1                        # test against the live server
.\run_local_test.ps1 -Url ws://127.0.0.1:8787   # test against wrangler dev
npx wrangler tail matticus-hq-godot-game-servers  # watch live logs
```

## Why a relay and not WebRTC peer-to-peer

Godot's WebRTC needs the 35 MB `webrtc-native` plugin in every desktop game,
and direct connections fail on some home and mobile networks, which then needs
a TURN relay anyway (Cloudflare TURN: 1,000 GB a month free, then $0.05/GB).
For a few friends, relaying through Cloudflare is simpler, always connects, and
is free. The room already forwards `{"t":"signal"}` messages, so a WebRTC
upgrade can be added later without changing the server if lag ever matters.

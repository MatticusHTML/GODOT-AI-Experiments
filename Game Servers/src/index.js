// Matticus HQ Godot game servers
// A tiny room-code lobby + relay for Godot games, on Cloudflare Workers.
//
//   wss://<worker>/host          -> makes a new room, you become peer 1 (the host)
//   wss://<worker>/join/<CODE>   -> joins that room as a client
//   https://<worker>/            -> plain text "it's alive" page
//
// Each room is one Durable Object. It hands out Godot-style peer ids, tells
// everyone who joined or left, and passes game packets between players.
//
// Packets (binary WebSocket frames):
//   client -> server: [int32 LE target][payload]
//       target  0 = everyone else, >0 = that peer, <0 = everyone except -target
//   server -> client: [int32 LE sender][payload]
//
// Control messages (text WebSocket frames, JSON):
//   server -> client: {"t":"welcome","id":N,"code":"ABCDE","peers":[...]}
//                     {"t":"peer_joined","id":N}   {"t":"peer_left","id":N}
//                     {"t":"error","msg":"..."}
//   client -> server: {"t":"signal","to":N,"data":...}  (forwarded as
//                     {"t":"signal","from":N,"data":...}, for a later WebRTC upgrade)
//                     {"t":"kick","id":N}  (host only)
//   "ping" -> "pong" is answered without waking the room.

import { DurableObject } from "cloudflare:workers";

const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // no 0/O, 1/I/L
const CODE_LENGTH = 5;
const MAX_PLAYERS = 8;
const MAX_PACKET_BYTES = 64 * 1024;

function makeCode() {
  const bytes = new Uint8Array(CODE_LENGTH);
  crypto.getRandomValues(bytes);
  let code = "";
  for (const b of bytes) code += CODE_ALPHABET[b % CODE_ALPHABET.length];
  return code;
}

function normaliseCode(raw) {
  const code = decodeURIComponent(raw || "").trim().toUpperCase();
  if (code.length !== CODE_LENGTH) return null;
  for (const ch of code) if (!CODE_ALPHABET.includes(ch)) return null;
  return code;
}

function text(body, status = 200) {
  return new Response(body, {
    status,
    headers: { "content-type": "text/plain; charset=utf-8", "access-control-allow-origin": "*" },
  });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const parts = url.pathname.split("/").filter(Boolean);
    const isUpgrade = (request.headers.get("Upgrade") || "").toLowerCase() === "websocket";

    if (parts.length === 0) {
      const ws = (url.protocol === "http:" ? "ws://" : "wss://") + url.host;
      return text(
        "Matticus HQ Godot game servers: online.\n" +
          "Host a room:  " + ws + "/host\n" +
          "Join a room:  " + ws + "/join/CODE\n"
      );
    }
    if (parts[0] === "health") return text("ok");

    if (parts[0] === "host") {
      if (!isUpgrade) return text("Connect with a WebSocket to host a room.", 426);
      // Pick a free code. A room is "taken" while anyone is connected to it.
      for (let attempt = 0; attempt < 8; attempt++) {
        const code = makeCode();
        const stub = env.ROOMS.get(env.ROOMS.idFromName(code));
        const res = await stub.fetch(withRoom(request, code, "host"));
        if (res.status !== 409) return res;
      }
      return text("Could not find a free room code, try again.", 503);
    }

    if (parts[0] === "join") {
      if (!isUpgrade) return text("Connect with a WebSocket to join a room.", 426);
      const code = normaliseCode(parts[1]);
      if (!code) return text("That is not a valid room code.", 400);
      const stub = env.ROOMS.get(env.ROOMS.idFromName(code));
      return stub.fetch(withRoom(request, code, "join"));
    }

    return text("Not found.", 404);
  },
};

function withRoom(request, code, mode) {
  const headers = new Headers(request.headers);
  headers.set("X-Room-Code", code);
  headers.set("X-Room-Mode", mode);
  return new Request(request.url, { method: "GET", headers });
}

export class GameRoom extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    // Answer keep-alive pings without waking the room (keeps it free while idle).
    this.ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
  }

  // Everyone currently in the room: Map<peerId, WebSocket>.
  players() {
    const map = new Map();
    for (const ws of this.ctx.getWebSockets()) {
      const info = ws.deserializeAttachment();
      if (info && ws.readyState === WebSocket.OPEN) map.set(info.id, ws);
    }
    return map;
  }

  async fetch(request) {
    const code = request.headers.get("X-Room-Code");
    const mode = request.headers.get("X-Room-Mode");
    const players = this.players();

    let id;
    if (mode === "host") {
      if (this.ctx.getWebSockets().length > 0) return text("Room code in use.", 409);
      id = 1;
    } else {
      // Refuse with a proper WebSocket close so Godot can show the reason.
      let problem = null;
      if (!players.has(1)) problem = "No room with that code (is the host still in it?)";
      else if (players.size >= MAX_PLAYERS) problem = "That room is full.";
      if (problem) return this.refuse(problem);
      do {
        id = 2 + Math.floor(Math.random() * 2147483000);
      } while (players.has(id));
    }

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ id, code });

    server.send(JSON.stringify({ t: "welcome", id, code, peers: [...players.keys()] }));
    const joined = JSON.stringify({ t: "peer_joined", id });
    for (const ws of players.values()) safeSend(ws, joined);

    return new Response(null, { status: 101, webSocket: client });
  }

  refuse(msg) {
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    server.accept();
    server.send(JSON.stringify({ t: "error", msg }));
    server.close(4000, msg.slice(0, 120));
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, message) {
    const me = ws.deserializeAttachment();
    if (!me) return;

    if (typeof message !== "string") {
      // Game packet: rewrite the target header into the sender id and pass it on.
      if (message.byteLength < 4 || message.byteLength > MAX_PACKET_BYTES) return;
      const view = new DataView(message);
      const target = view.getInt32(0, true);
      view.setInt32(0, me.id, true);
      const players = this.players();
      if (target > 0) {
        const to = players.get(target);
        if (to) safeSend(to, message);
      } else {
        for (const [pid, to] of players) {
          if (pid === me.id || pid === -target) continue;
          safeSend(to, message);
        }
      }
      return;
    }

    let msg;
    try {
      msg = JSON.parse(message);
    } catch {
      return;
    }
    const players = this.players();
    if (msg.t === "signal" && typeof msg.to === "number") {
      const to = players.get(msg.to);
      if (to) safeSend(to, JSON.stringify({ t: "signal", from: me.id, data: msg.data }));
    } else if (msg.t === "kick" && me.id === 1 && typeof msg.id === "number" && msg.id !== 1) {
      const to = players.get(msg.id);
      if (to) {
        safeSend(to, JSON.stringify({ t: "error", msg: "You were removed by the host." }));
        try { to.close(4001, "You were removed by the host."); } catch {}
        this.left(msg.id);
      }
    }
  }

  async webSocketClose(ws, code, reason) {
    try { ws.close(code === 1005 ? 1000 : code, "Bye"); } catch {}
    const me = ws.deserializeAttachment();
    if (me) this.left(me.id);
  }

  async webSocketError(ws) {
    const me = ws.deserializeAttachment();
    try { ws.close(1011, "Error"); } catch {}
    if (me) this.left(me.id);
  }

  left(id) {
    const players = this.players();
    players.delete(id);
    if (id === 1) {
      // The host is the game server: when they go, the room ends.
      for (const ws of players.values()) {
        safeSend(ws, JSON.stringify({ t: "error", msg: "The host left, room closed." }));
        try { ws.close(4002, "The host left, room closed."); } catch {}
      }
      return;
    }
    const msg = JSON.stringify({ t: "peer_left", id });
    for (const ws of players.values()) safeSend(ws, msg);
  }
}

function safeSend(ws, data) {
  try {
    ws.send(data);
  } catch {}
}

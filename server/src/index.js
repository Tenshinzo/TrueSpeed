// Vermittlung für TrueSpeed: führt die Liste offener Welten und reicht beim Beitreten die
// Verbindungsdaten weiter. Danach reden die Spieler direkt miteinander, Spieldaten, Chat und
// Stimme laufen nie hier durch. Es wird nichts gespeichert.
import { DurableObject } from "cloudflare:workers";

const MOST_SOCKETS = 600;
const MOST_PER_ADDRESS = 12;
const MOST_MESSAGE = 16 * 1024;
const SILENT = 100_000; // Millisekunden ohne Lebenszeichen, danach gilt ein Host als weg

export default {
	async fetch(request, env) {
		if (new URL(request.url).pathname !== "/ws") return new Response("TrueSpeed Lobby läuft.\n", { headers: { "content-type": "text/plain; charset=utf-8" } });
		if (request.headers.get("Upgrade") !== "websocket") return new Response("WebSocket erwartet", { status: 426 });
		return env.LOBBY.get(env.LOBBY.idFromName("main")).fetch(request);
	},
};

const text = (v, n) => String(v ?? "").replace(/[\p{C}]/gu, "").trim().slice(0, n);
const whole = (v, low, high) => Math.min(high, Math.max(low, Math.trunc(Number(v)) || low));

export class Lobby extends DurableObject {
	constructor(ctx, env) {
		super(ctx, env);
		this.budget = new Map(); // Nachrichten je Verbindung, gegen Überflutung
		ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
	}

	async fetch(request) {
		const all = this.ctx.getWebSockets();
		const address = request.headers.get("CF-Connecting-IP") ?? "";
		if (all.length >= MOST_SOCKETS || this.ctx.getWebSockets("ip:" + address).length >= MOST_PER_ADDRESS)
			return new Response("Zu viele Verbindungen", { status: 429 });
		const [client, server] = Object.values(new WebSocketPair());
		this.ctx.acceptWebSocket(server, ["ip:" + address]);
		server.serializeAttachment({ role: "", since: Date.now() });
		return new Response(null, { status: 101, webSocket: client });
	}

	async webSocketMessage(ws, raw) {
		if (typeof raw !== "string" || raw.length > MOST_MESSAGE || !this.allowed(ws)) return ws.close(1008, "zu viel");
		let m;
		try {
			m = JSON.parse(raw);
		} catch {
			return;
		}
		if (!m || typeof m !== "object") return;
		const me = ws.deserializeAttachment();
		if (m.t === "list") {
			this.send(ws, { t: "list", worlds: this.worlds() });
		} else if (m.t === "host" && !me.role) {
			const name = text(m.name, 30);
			if (!name) return;
			const id = crypto.randomUUID().slice(0, 13);
			ws.serializeAttachment({ ...me, role: "host", id, name, players: whole(m.players, 1, 64), most: whole(m.most, 1, 64), locked: !!m.locked, protocol: whole(m.protocol, 0, 1e6) });
			this.send(ws, { t: "hosting", id, ice: await this.ice() });
		} else if (m.t === "update" && me.role === "host") {
			ws.serializeAttachment({ ...me, players: whole(m.players, 1, 64) });
		} else if (m.t === "join" && !me.role) {
			const host = this.find((a) => a.role === "host" && a.id === m.id);
			if (!host) return this.send(ws, { t: "gone" });
			const peer = 2 + (crypto.getRandomValues(new Uint32Array(1))[0] % 2147483645);
			ws.serializeAttachment({ ...me, role: "guest", host: m.id, peer });
			const ice = await this.ice();
			this.send(ws, { t: "joined", peer, ice });
			this.send(host, { t: "peer", peer, ice });
		} else if (m.t === "signal" && m.data && typeof m.data === "object") {
			if (me.role === "guest") {
				const host = this.find((a) => a.role === "host" && a.id === me.host);
				if (host) this.send(host, { t: "signal", peer: me.peer, data: m.data });
			} else if (me.role === "host") {
				const guest = this.find((a) => a.role === "guest" && a.host === me.id && a.peer === m.peer);
				if (guest) this.send(guest, { t: "signal", peer: 1, data: m.data });
			}
		}
	}

	webSocketClose(ws, code) {
		this.budget.delete(ws);
		try {
			ws.close(code === 1005 || code === 1006 ? 1000 : code);
		} catch {}
	}

	webSocketError(ws) {
		this.budget.delete(ws);
	}

	worlds() {
		const out = [];
		for (const ws of this.ctx.getWebSockets()) {
			const a = ws.deserializeAttachment();
			if (a?.role !== "host") continue;
			const seen = this.ctx.getWebSocketAutoResponseTimestamp(ws)?.getTime() ?? a.since;
			if (Date.now() - seen > SILENT) {
				ws.close(1001, "still");
				continue;
			}
			out.push({ id: a.id, name: a.name, players: a.players, most: a.most, locked: a.locked, protocol: a.protocol });
			if (out.length >= 100) break;
		}
		return out;
	}

	find(match) {
		return this.ctx.getWebSockets().find((ws) => match(ws.deserializeAttachment() ?? {}));
	}

	send(ws, data) {
		try {
			ws.send(JSON.stringify(data));
		} catch {}
	}

	/** 60 Nachrichten auf Vorrat, 5 pro Sekunde kommen nach */
	allowed(ws) {
		const now = Date.now();
		const b = this.budget.get(ws) ?? { left: 60, at: now };
		b.left = Math.min(60, b.left + ((now - b.at) / 1000) * 5) - 1;
		b.at = now;
		this.budget.set(ws, b);
		return b.left >= 0;
	}

	/** STUN findet die eigene Adresse heraus. TURN hilft bei strengen Routern und ist freiwillig. */
	async ice() {
		const list = [{ urls: ["stun:stun.cloudflare.com:3478", "stun:stun.l.google.com:19302"] }];
		if (!this.env.TURN_KEY_ID || !this.env.TURN_KEY_TOKEN) return list;
		try {
			const r = await fetch(`https://rtc.live.cloudflare.com/v1/turn/keys/${this.env.TURN_KEY_ID}/credentials/generate-ice-servers`, {
				method: "POST",
				headers: { Authorization: `Bearer ${this.env.TURN_KEY_TOKEN}`, "Content-Type": "application/json" },
				body: JSON.stringify({ ttl: 21600 }),
			});
			const turn = (await r.json()).iceServers;
			if (r.ok && turn) return [...list, ...[turn].flat()];
		} catch {}
		return list;
	}
}

// Vermittlung für TrueSpeed: führt die Liste offener Welten und reicht beim Beitreten die
// Verbindungsdaten weiter. Danach reden die Spieler direkt miteinander, Spieldaten, Chat und
// Stimme laufen nie hier durch. Außerdem macht sie aus Fehlermeldungen Tickets auf GitHub. Gespeichert wird
// nur einen Tag lang, wie viele Meldungen kamen, mit verschlüsselter Adresse.
import { DurableObject } from "cloudflare:workers";

const MOST_SOCKETS = 600;
const MOST_PER_ADDRESS = 12;
const MOST_MESSAGE = 16 * 1024;
const SILENT = 100_000; // Millisekunden ohne Lebenszeichen, danach gilt ein Host als weg

const REPO = "Tenshinzo/TrueSpeed";
const REPORTS_PER_ADDRESS = 3; // pro Stunde
const REPORTS_PER_DAY = 30; // insgesamt
const HOUR = 3_600_000;

export default {
	async fetch(request, env) {
		if (new URL(request.url).pathname === "/report") return report(request, env);
		if (new URL(request.url).pathname !== "/ws") return new Response("TrueSpeed lobby is running.\n", { headers: { "content-type": "text/plain; charset=utf-8" } });
		if (request.headers.get("Upgrade") !== "websocket") return new Response("WebSocket expected", { status: 426 });
		return env.LOBBY.get(env.LOBBY.idFromName("main")).fetch(request);
	},
};

const text = (v, n) => String(v ?? "").replace(/[\p{C}]/gu, "").trim().slice(0, n);
const answer = (status, data = {}) => Response.json(data, { status });

/** Nimmt aus Texten heraus, was nicht öffentlich werden soll, und alles, was den Codeblock verlassen könnte. */
const safe = (v, n) =>
	String(v ?? "")
		.replace(/\r\n?/g, "\n")
		.replace(/[^\P{C}\n\t]/gu, "")
		.replace(/~{3,}/g, "~~")
		.replace(/([a-z]:[\\/]+users|\/home|\/users)[\\/]+[^\\/\s"']+/gi, "~")
		.replace(/[\w.+-]+@[\w-]+(\.[\w-]+)+/g, "[email removed]")
		.replace(/\b\d{1,3}(\.\d{1,3}){3}\b/g, "[address removed]")
		.trim()
		.slice(0, n);

/** Fehlermeldung aus dem Spiel: wird ein Ticket im Repository. GITHUB_TOKEN ist ein Geheimnis des Workers. */
async function report(request, env) {
	if (request.method !== "POST") return answer(405);
	if (!env.GITHUB_TOKEN) return answer(503);
	// Nur das Spiel schickt JSON ohne Origin, fremde Webseiten kommen hier nicht durch.
	if (request.headers.has("Origin") || Number(request.headers.get("Content-Length") ?? Infinity) > 40_000) return answer(400);
	let m;
	try {
		m = await request.json();
	} catch {
		return answer(400);
	}
	const words = safe(m?.text, 4000);
	if (words.length < 10) return answer(400);
	const details = safe(m.details, 4000);
	const version = safe(m.version, 20).replace(/[^\w.-]/g, "");
	const lobby = env.LOBBY.get(env.LOBBY.idFromName("main"));
	if (!(await lobby.mayReport(request.headers.get("CF-Connecting-IP") ?? ""))) return answer(429);
	const first = words.split("\n")[0];
	const parts = ["_Reported from the game._", "~~~text\n" + words + "\n~~~"];
	if (details) parts.push("**Technical details**", "~~~text\n" + details + "\n~~~");
	const r = await fetch(`https://api.github.com/repos/${REPO}/issues`, {
		method: "POST",
		headers: { Authorization: `Bearer ${env.GITHUB_TOKEN}`, Accept: "application/vnd.github+json", "User-Agent": "truespeed-lobby", "Content-Type": "application/json" },
		body: JSON.stringify({ title: `[${version || "?"}] ` + (first.length > 80 ? first.slice(0, 79) + "…" : first), body: parts.join("\n\n"), labels: ["bug"] }),
	});
	if (!r.ok) {
		console.error("GitHub antwortet", r.status);
		return answer(502);
	}
	return answer(201, { number: (await r.json()).number });
}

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
			return new Response("Too many connections", { status: 429 });
		const [client, server] = Object.values(new WebSocketPair());
		this.ctx.acceptWebSocket(server, ["ip:" + address]);
		server.serializeAttachment({ role: "", since: Date.now() });
		return new Response(null, { status: 101, webSocket: client });
	}

	/** Zählt Meldungen je Adresse und insgesamt. Die Adresse wird nur als Prüfsumme mit Tagesdatum abgelegt. */
	async mayReport(address) {
		const now = Date.now();
		const day = new Date(now).toISOString().slice(0, 10);
		const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(day + address));
		const who = [...new Uint8Array(hash, 0, 8)].map((b) => b.toString(16).padStart(2, "0")).join("");
		const log = ((await this.ctx.storage.get("reports")) ?? []).filter((e) => now - e.at < 24 * HOUR);
		if (log.length >= REPORTS_PER_DAY || log.filter((e) => e.who === who && now - e.at < HOUR).length >= REPORTS_PER_ADDRESS) return false;
		await this.ctx.storage.put("reports", [...log, { who, at: now }]);
		return true;
	}

	async webSocketMessage(ws, raw) {
		if (typeof raw !== "string" || raw.length > MOST_MESSAGE || !this.allowed(ws)) return ws.close(1008, "too much");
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

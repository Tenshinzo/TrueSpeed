# Vermittlung

Kleiner Dienst für Cloudflare Workers. Er führt die Liste offener Welten und stellt Gast und Host einander
vor. Spieldaten, Chat und Stimme laufen nicht hier durch, gespeichert wird nichts.

## Einrichten (kostenloser Tarif genügt)

1. Bei https://dash.cloudflare.com anmelden, **Workers & Pages** öffnen, **Create application**, **GitHub** wählen.
2. Das Repository auswählen. Name: `truespeed-lobby`, Root directory: `server`. **Save and Deploy**.
3. Die Adresse `https://truespeed-lobby.<name>.workers.dev` in `project.godot` eintragen, als
   `lobby="wss://truespeed-lobby.<name>.workers.dev/ws"` im Abschnitt `[truespeed]`.

Freiwillig: Mit den Geheimnissen `TURN_KEY_ID` und `TURN_KEY_TOKEN` (Cloudflare Realtime, TURN) klappt die
Verbindung auch hinter sehr strengen Routern. Sie gehören nur in die Einstellungen des Workers, nie ins Repository.

## Lokal testen

`npm install`, `npm run dev`, dann das Spiel mit der Umgebungsvariable `TRUESPEED_LOBBY=ws://127.0.0.1:8787/ws` starten.

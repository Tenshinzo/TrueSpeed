# Vermittlung

Kleiner Dienst für Cloudflare Workers. Er führt die Liste offener Welten und stellt Gast und Host einander
vor. Spieldaten, Chat und Stimme laufen nicht hier durch. Außerdem macht er aus Fehlermeldungen Tickets auf GitHub.

## Einrichten (kostenloser Tarif genügt)

1. Bei https://dash.cloudflare.com anmelden, **Workers & Pages** öffnen, **Create application**, **GitHub** wählen.
2. Das Repository auswählen. Name: `truespeed-lobby`, Root directory: `server`. **Save and Deploy**.
3. Die Adresse `https://truespeed-lobby.<name>.workers.dev` in `project.godot` eintragen, als
   `lobby="wss://truespeed-lobby.<name>.workers.dev/ws"` im Abschnitt `[truespeed]`.

Freiwillig: Mit den Geheimnissen `TURN_KEY_ID` und `TURN_KEY_TOKEN` (Cloudflare Realtime, TURN) klappt die
Verbindung auch hinter sehr strengen Routern. Sie gehören nur in die Einstellungen des Workers, nie ins Repository.

## Fehlermeldungen als Tickets

1. Auf https://github.com/settings/personal-access-tokens/new einen Token anlegen: **Only select repositories** mit
   diesem Repository, unter **Permissions** nur **Issues: Read and write**.
2. In Cloudflare beim Worker unter **Settings**, **Variables and Secrets** als Typ **Secret** mit dem Namen
   `GITHUB_TOKEN` eintragen und **Deploy** drücken. Er gehört nie ins Repository oder ins Spiel.

Grenzen: 3 Meldungen pro Stunde und Adresse, 30 pro Tag insgesamt. E-Mail- und IP-Adressen und Benutzerordner werden
aus dem Text entfernt. Ohne Token antwortet der Dienst mit 503, das Spiel sagt dann, dass es noch nicht eingerichtet ist.

## Lokal testen

`npm install`, `npm run dev`, dann das Spiel mit der Umgebungsvariable `TRUESPEED_LOBBY=ws://127.0.0.1:8787/ws` starten.

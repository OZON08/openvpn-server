# Changelog

## [Unveröffentlicht]

## [v0.7.2]

> **Update:** Wer Zugriffsrechte je IP-Bereich nutzt (`config/access.conf`), sollte bald aktualisieren. Das Tag `ozon08/openvpn-server:0.7` bekommt diese Version, sonst ändert sich nichts: Compose-Datei, PKI, Clients und `server.conf` bleiben, die Clients verbinden sich nach einer kurzen Unterbrechung neu.

### Behoben

- **Container wurde nach etwa zweieinhalb Stunden `unhealthy`, wenn `config/access.conf` existiert** (`Dockerfile`): Alle zwei Sekunden blieb ein beendeter Prozess `timeout` liegen, bis das Prozesslimit des Containers erreicht war. Danach scheiterten der Healthcheck und `docker exec`, geänderte Zugriffsrechte galten nicht mehr. Bestehende Verbindungen liefen weiter. Jetzt räumt `tini` als PID 1 solche Prozesse weg und gibt Signale wie bei `docker stop` an OpenVPN weiter. Wer sich mit `init: true` in der Compose-Datei beholfen hat, kann die Zeile entfernen oder stehen lassen. ([#26](https://github.com/OZON08/openvpn-server/issues/26))
- **QR-Code für 2FA auf Servern ohne `openvpn-ui`** (`bin/oath-sec-gen.sh`, `bin/genclient.sh`, neu `bin/common.sh`): Dem Image fehlte `qrencode`, deshalb entstand kein Bild. Jetzt legen beide Skripte den QR-Code in `clients` ab, lesbar nur für den Besitzer. Einen schon vergebenen 2FA-Namen lehnen sie ab: Bisher zeigten sie einen neuen Schlüssel an, der nie funktionierte, weil der Server den ersten verwendet.

## [v0.7.1]

> **Update:** Das Tag `ozon08/openvpn-server:0.7` bekommt diese Version, sonst ändert sich nichts: PKI, Clients und `server.conf` bleiben, die Clients verbinden sich nach einer kurzen Unterbrechung neu. Bitte außerdem das neue `backup.sh` holen und ein neues Backup anlegen.

### Geändert

- **`openvpn-ui` 0.13 in den Vorlagen** (`docker-compose.yml`, `README.md`): Die Tags `0.11` und `0.12` bleiben bei 0.11.0 und 0.12.1 stehen und bekommen keine Sicherheitsfixes mehr. Bitte in der eigenen Compose-Datei auf `ozon08/openvpn-ui:0.13` ändern. Neu sind Zugriffsrechte je IP-Bereich, die rechtzeitige Erneuerung der Sperrliste und auf Wunsch der CA-Schlüssel in einem eigenen Container. Zertifikate und `.ovpn`-Dateien bleiben unverändert.
- **Anleitung ergänzt** (`README.md`): Wo der CA-Schlüssel liegen kann, mit Übersicht der Container, dazu Backup, Update und die aktuellen Verzeichnisse.

### Behoben

- **Skripte für Server ohne `openvpn-ui`** (`bin/genclient.sh`, `bin/revoke.sh`, `bin/rmcert.sh`, neu `bin/pki.sh`): Sie brachen sofort ab, weil sie eine Datei aus dem Container `openvpn-ui` suchten. Jetzt erstellen, widerrufen und entfernen sie Clients in der eingehängten PKI. Ein Widerruf erfasst alle Zertifikate des Clients und meldet einen Fehler, falls eines gültig bleibt. Ein entfernter Client bleibt widerrufen, das Zertifikat des Servers lässt sich nicht versehentlich widerrufen, und neben `openvpn-ui` verweigern sie die Arbeit mit einem Hinweis.
- **`backup.sh` sicherte `server.conf` und `.env` nicht.** Bitte das aktuelle Skript nehmen und ein neues Backup anlegen. Es sichert jetzt auch `checkpsw.sh` und den Ordner `ca` eines Signierers und funktioniert ohne `openvpn-ui`. Ein unvollständiges Backup lehnt es ab, bevor es etwas löscht. Bisher löschte es zuerst und brach dann ab. Zertifikate, die nach dem Backup widerrufen wurden, würden durch das Wiederherstellen wieder gültig. Das Skript nennt sie jetzt und fragt noch einmal nach. Backups kann nur noch ihr Besitzer öffnen.
- **Falsche Angabe in der Anleitung** (`README.md`): Ein widerrufenes Zertifikat wird bei der nächsten Verbindung sofort abgewiesen, dafür ist kein Neustart nötig.

## [v0.7.0]

> **Update:** Bitte das Image-Tag von `ozon08/openvpn-server:0.6` auf `ozon08/openvpn-server:0.7` ändern. `0.6` bleibt bei 0.6.5 stehen und bekommt keine Sicherheitsfixes mehr. Von 0.6.5 aus ändert sich sonst nichts: PKI, Clients, `server.conf` und die Rechte bleiben, die Clients verbinden sich nach einer kurzen Unterbrechung neu.

### Neu

- **Zugriffsrechte je IP-Bereich** (`bin/access.sh`, `docker-entrypoint.sh`): Clients eines Bereichs erreichen nur das Heimnetz oder nur das Internet. Die Rechte stehen in `config/access.conf`, gelten nach wenigen Sekunden und trennen keinen Client. Der Server nimmt nur Adressen und zwei feste Wörter an und baut die Firewall-Regeln selbst. Bei einem Fehler in der Datei gelten die letzten Rechte weiter. Gibt es keine, startet OpenVPN mit der fehlerhaften Datei nicht. `openvpn-ui` bekommt mit 0.12 eine Seite dafür, bis dahin lässt sich die Datei von Hand schreiben.

### Behoben

- **Anleitung für feste IPs im Gäste-Netz** (`README.md`): Dateien in `staticclients` mit einer Adresse außerhalb des `server`-Netzes, etwa `10.0.71.2`, brauchen zusätzlich `push "route-gateway 10.0.71.1"`. Ohne diese Zeile verbindet sich der Client, sein Datenverkehr läuft aber am VPN vorbei. Vorhandene Dateien bitte prüfen und ergänzen, die Zeile gilt ab der nächsten Verbindung. Zertifikate und `.ovpn`-Dateien bleiben unverändert.

### Geändert

- **`openvpn-ui` 0.11 in den Vorlagen** (`docker-compose.yml`, `README.md`): Die Tags `0.9` und `0.10` bleiben bei 0.9.11 und 0.10.1 stehen und bekommen keine Sicherheitsfixes mehr. Bitte in der eigenen Compose-Datei auf `ozon08/openvpn-ui:0.11` ändern. Neu sind IP-Bereiche mit änderbaren festen Adressen und die Zwei-Faktor-Anmeldung für die Oberfläche. Deren Datei `db/2fa.key` gehört mit ins Backup.

## [v0.6.5]

> **Update:** Von 0.6.4 aus ändert sich nur das Image. PKI, Clients und `server.conf` bleiben unverändert, die Clients verbinden sich nach einer kurzen Unterbrechung neu.

### Sicherheit

- **Nächtliche Sicherheitsfixes für das veröffentlichte Image**: Ein Lauf in `openvpn-ui` sucht bekannte Lücken, baut das Image neu und veröffentlicht es erst nach bestandenen Tests. Dafür gibt es das Tag `0.6`, das jetzt auch in den Compose-Dateien steht. Das automatische Veröffentlichen ist noch nicht eingeschaltet.
- **Tests vor jedem Release**: `tests/run.sh` läuft jetzt auf GitHub.

### Neu

- **Version für die Oberfläche** (`Dockerfile`, `docker-entrypoint.sh`): Der Server legt seine Version beim Start in `run/version` ab. `openvpn-ui` ab 0.9.10 zeigt sie auf der Startseite.
- **Anleitung zum Mitentwickeln**: `CONTRIBUTING.md`, `SECURITY.md` und Vorlagen für Issues und Pull Requests

## [v0.6.4]

### Sicherheit

- **Management-Interface läuft über einen Unix-Socket** (`server.conf`, `docker-entrypoint.sh`, `docker-compose.yml`, `docker-compose-no-ui.yml`)
  Port 2080 entfällt. Der Socket liegt unter `/etc/openvpn/run/mi.sock`. Das Verzeichnis `run` gehört `root` mit GID `61194` (`OPENVPN_MI_GID`) und hat Modus `0750`, weil der Socket selbst für alle offen ist. Bestehende Configs mit Port 2080 werden beim Start umgestellt, sobald `./run:/etc/openvpn/run` gemountet ist. Der Healthcheck prüft jetzt Socket und Prozess.
  > **Hinweis:** Benötigt eine aktuelle `openvpn-ui`, die den Socket verwendet, und die neue Volume-Zeile in der Compose-Datei. Eine ältere `openvpn-ui` kann den Socket nicht nutzen und öffnet `run` bei ihrem Start für GID 1000, deshalb beide Images gemeinsam aktualisieren.
- **`server.conf` wird vor dem Start geprüft** (`bin/check-config.sh`, `docker-entrypoint.sh`)
  Die UI kann `server.conf` schreiben, und OpenVPN startet als root. Eine Zeile wie `up /etc/openvpn/config/x.sh` lief deshalb als root im Container. Erlaubt sind jetzt nur noch `client-disconnect.sh`, `oath.sh` und eigene Skripte direkt in `/etc/openvpn/` oder `/opt/app/`. Alle übrigen Einstellungen müssen auf einer Liste bekannter, harmloser Einstellungen stehen, `plugin`, `config` und unbekannte werden abgelehnt. OpenVPN startet aus einer geprüften Kopie und führt die Adressliste in `run/ipp.txt` statt in `pki/ipp.txt`, bestehende Adressen werden übernommen. Beim Anlegen einer PKI wird auch `easy-rsa.vars` geprüft (`bin/check-vars.sh`), weil EasyRSA die Datei als Shell-Skript ausführt.
  > **Hinweis:** Liegen eigene Skripte woanders, startet OpenVPN nach dem Update nicht und nennt die Zeile im Log. `OPENVPN_SKIP_CONFIG_CHECK=true` schaltet beide Prüfungen ab. Die Compose-Dateien binden `fw-rules.sh` und `checkpsw.sh` jetzt nur lesbar ein.
- **2FA akzeptierte den Code eines beliebigen Nutzers** (`bin/oath.sh`)
  Der Benutzername wirkte als Suchmuster, mit `.*` reichte irgendein gültiger Code. Der Name muss jetzt genau passen und zum Zertifikat gehören. Ein gültiges Client-Zertifikat war immer nötig.

### Geändert

- **Basis-Image `alpine:3.25`** (`Dockerfile`)
  Damit steigen OpenVPN von 2.6.20 auf 2.7.10, easy-rsa von 3.2.1 auf 3.2.5 und OpenSSL von 3.3 auf 3.5. Bestehende PKIs und Clients mit OpenVPN 2.6 funktionieren im Test weiter.
- **Dev-Image wie bei `openvpn-ui`** (`.github/workflows/docker-build-dev.yml`, `.github/workflows/docker-build.yml`)
  Ein Push auf `main` baut nur noch `ozon08/openvpn-server:dev` für amd64. `latest` und die Versions-Tags entstehen nur noch aus einem Git-Tag `v*`. Der Tag `main` wird nicht mehr aktualisiert.

- **SBOM am Image** (`.github/workflows/docker-build-dev.yml`, `.github/workflows/docker-build.yml`)
  Jedes Image enthält eine Stückliste aller Pakete (SPDX) und einen Herkunftsnachweis als Attestation.
- **`bind-tools` entfernt** (`Dockerfile`)
  Kein Skript nutzt das Paket. Eigene Skripte mit `dig` müssen auf `nslookup` aus BusyBox umsteigen.

### Behoben

- **Gesperrte Zertifikate wurden bei `pki` mit Modus `0700` weiter akzeptiert** (`docker-entrypoint.sh`)
  OpenVPN läuft als `nobody` und konnte `crl.pem` dann nicht neu lesen, im Log stand nur `Failed to stat CRL file`. Dasselbe galt für `staticclients`, statische Adressen wurden still ignoriert. Der Container gibt `nobody` beim Start nun genau diesen Zugriff, private Schlüssel bleiben geschützt.
- **OpenVPN läuft als PID 1** (`docker-entrypoint.sh`)
  `docker stop` erreicht OpenVPN jetzt direkt, Clients erhalten beim Stoppen die Reset-Meldung vom Server.
- **Logs für die UI lesbar** (`docker-entrypoint.sh`)
  `openvpn.log` und `openvpn-status.log` erhalten die Socket-Gruppe und Modus `0640`. Das Monitoring von `openvpn-ui` schlug zuvor mit `permission denied` fehl.
- **`start_period` auf `7200s`** (`docker-compose.yml`, `docker-compose-no-ui.yml`)
  Die DH-Erzeugung kann auf langsamen Rechnern länger als 900 Sekunden dauern. Die UI startete dann wegen `depends_on` nicht.

### Dokumentation

- **Hinweise aus der ersten Umstellung einer bestehenden Installation** (`README.md`, `docs/management-unix-socket.md`)
  Ohne `privileged` ist `/proc/sys` schreibgeschützt. Ein eigenes `up`-Skript mit `sysctl -w` beendet OpenVPN deshalb beim Start. Dazu kommen Hinweise zu angehängten Containern, zum Admin-Passwort bei bestehender Datenbank und zu eigenen Zeilen in `server.conf`.
- **Regeln für das Gäste-Netz** (`README.md`)
  Die Standardregeln sperren `GUEST_SUB` nur für `HOME_SUB`. Das README beschreibt jetzt, wie sich Gäste auf Internet und DNS beschränken lassen.
- **Beispiele ohne `privileged`** (`README.md`)
  Compose- und `docker run`-Beispiel nutzen wie die Compose-Dateien `NET_ADMIN`, `/dev/net/tun` und `sysctls`.
- **`.env.example` ergänzt**
  `README.md` und `DOCKER_HUB.md` verweisen darauf, die Datei fehlte aber im Repo.

### Sicherheit, Compose

- **`openvpn-ui` sieht nur noch, was sie verwaltet** (`docker-compose.yml`, `README.md`)
  `./:/etc/openvpn` und `docker.sock` entfallen, die UI sieht `.env` und `fw-rules.sh` dadurch nicht mehr. Das braucht ein aktuelles `openvpn-ui`-Image, das `restart: always` für seine Neustart-Buttons nutzt und als UID und GID `61195` läuft.

## [v0.6.3]

### Sicherheit

- **`privileged: true` aus `openvpn`-Service entfernt** (`docker-compose.yml`, `docker-compose-no-ui.yml`)
  Defense-in-depth gegen Kernel-LPE-Lücken wie **CVE-2026-31431 ("Copy Fail")** im `algif_aead`-Modul (AF_ALG Crypto API). `privileged: true` deaktivierte Dockers Default-seccomp- und AppArmor-Profile, wodurch Container-Prozesse den verwundbaren AF_ALG-Socket auf einem ungepatchten Host-Kernel triggern und über den Bug Root auf dem Host erlangen konnten — inklusive Container-Escape. Die Container laufen jetzt mit minimalen Rechten:
  - `cap_add: NET_ADMIN` (für `iptables` und `openvpn`-tun-Setup)
  - `devices: /dev/net/tun:/dev/net/tun` (ersetzt `mknod` im Entrypoint — der `mknod`-Aufruf bleibt als No-op-Fallback bestehen)
  - `sysctls: net.ipv4.ip_forward: "1"` (ersetzt das Schreiben in `/etc/sysctl.conf`; `sysctl -p` im Entrypoint bleibt kompatibel)

  > **Wichtig:** Das ist *kein* Fix für CVE-2026-31431 — Copy Fail muss auf dem **Host-Kernel** gepatcht werden (Distro-Updates seit Anfang Mai 2026 verfügbar). Alternative Host-Mitigation: `algif_aead` blacklisten (`echo "blacklist algif_aead" > /etc/modprobe.d/copyfail.conf`). Die Compose-Änderung reduziert die Auswirkungen einer Ausnutzung *aus dem Container heraus*.

---

## [v0.6.2]

### Neu

- **`client-disconnect.sh`-Hook im Image gebündelt** (`bin/client-disconnect.sh`, `Dockerfile`)
  Der Hook aus `openvpn-ui` v0.9.7 liegt jetzt fest im Image unter `/opt/app/bin/client-disconnect.sh` — kein Host-Mount mehr nötig. Das Skript postet bei jedem Disconnect die finalen Byte-Counter und Dauer an `openvpn-ui` (`/api/v1/monitor/disconnect`, authentifiziert via `X-Monitor-Token`). Aktivierung:
  1. `client-disconnect /opt/app/bin/client-disconnect.sh` in `server.conf` einkommentieren (die Zeile ist bereits im Template vorbereitet).
  2. Im openvpn-Container `OPENVPN_UI_URL=http://openvpn-ui:8080` und `OPENVPN_UI_HOOK_TOKEN=<token>` setzen — gleicher Wert wie `OPENVPN_UI_MONITORING_HOOK_TOKEN` beim openvpn-ui-Container.
  `script-security 2` wird weiterhin vom Entrypoint automatisch gesetzt.

- **Compose-Vorlage aktualisiert** (`docker-compose.yml`)
  Auskommentierte `OPENVPN_UI_URL` / `OPENVPN_UI_HOOK_TOKEN` im `openvpn`-Service-Block mit Kurzanleitung.

### Fixes

- **EasyRSA-Fehler beim ersten Start behoben** (`docker-entrypoint.sh`)
  Die `easy-rsa.vars` wird per Volume vom Host gemountet, weshalb der Dockerfile-`sed`-Fix nicht griff. Mit CRLF-Zeilenenden lieferte EasyRSA zerbrochene openssl-Argumente wie `-noencys 3650`. Der Entrypoint stripped das `\r` jetzt beim Kopieren nach `pki/vars`.

- **Healthcheck gefixt** (`docker-compose.yml`, `docker-compose-no-ui.yml`)
  `CMD-SHELL` benutzt `/bin/sh` (in Alpine `ash`), welches die `/dev/tcp/`-Syntax nicht unterstützt. Umgestellt auf explizites `bash -c`, da `bash` bereits im Image installiert ist. Zusätzlich wurde `start_period` auf `900s` erhöht, um die initiale 4096-Bit DH-Parameter-Generierung (kann 5-15 Minuten dauern) abzudecken.

- **`version`-Key aus `docker-compose-no-ui.yml` entfernt**
  Wurde in v0.6 für `docker-compose.yml` entfernt, war aber hier noch vorhanden.

---

## [v0.6.1]

- **CRLF-Zeilenenden in Shell-Scripts behoben** (`Dockerfile`, `.gitattributes`)
  Auf Windows gespeicherte Scripts enthielten `\r\n`-Zeilenenden. Linux konnte den Shebang `#!/bin/bash\r` nicht interpretieren, was zu `exec /opt/app/docker-entrypoint.sh: no such file or directory` führte.
  - `sed -i 's/\r$//'` im Dockerfile entfernt `\r` beim Build aus allen Scripts
  - `.gitattributes` hinzugefügt: erzwingt LF-Zeilenenden für `.sh`, `.conf`, `.vars`, `.cnf` und `Dockerfile`

---

## [v0.6]

### Sicherheit

- **`privileged: true` bei `openvpn-ui` entfernt** (`docker-compose.yml`)
  Der UI-Container lief zuvor mit vollen Host-Rechten, obwohl nur der Docker-Socket benötigt wird. Der Socket bleibt weiterhin über das Volume-Mount verfügbar.

- **Admin-Passwort aus Compose-Datei ausgelagert** (`docker-compose.yml`, `.env`)
  `OPENVPN_ADMIN_USERNAME` und `OPENVPN_ADMIN_PASSWORD` standen im Klartext in `docker-compose.yml` und waren damit Teil des Git-Verlaufs. Die Credentials wurden in eine `.env`-Datei verschoben, die über `.gitignore` vom Repository ausgeschlossen wird. Im Compose werden sie via `${VAR}` referenziert.

- **Management-Interface bindet jetzt nur auf localhost** (`server.conf`)
  `management 0.0.0.0 2080` wurde auf `management 127.0.0.1 2080` geändert. Das Interface ist damit nicht mehr im Docker-Netzwerk für andere Container erreichbar.

- **`tls-auth` in Server-Config ergänzt** (`server.conf`)
  Der HMAC-Key `ta.key` wurde zwar beim Start generiert und in Client-Configs eingebettet, vom Server selbst aber nie überprüft. Mit dem neuen Eintrag `tls-auth pki/ta.key 0` wird jedes Paket ohne gültigen HMAC vom Server sofort verworfen — schützt gegen DoS-Angriffe und Port-Scanning.
  > **Hinweis:** Siehe Abschnitt [PKI-Migration](#pki-migration) weiter unten.

- **RSA Key-Größe auf 4096 Bit erhöht** (`config/easy-rsa.vars`)
  `EASYRSA_KEY_SIZE` wurde von `2048` auf `4096` gesetzt. 2048-Bit gilt heute als Mindeststandard; 4096-Bit bietet deutlich mehr Sicherheitsmarge.
  > **Hinweis:** Wirkt nur bei einer neu generierten PKI. Siehe Abschnitt [PKI-Migration](#pki-migration).

- **TLS-Mindestversion auf 1.3 angehoben** (`config/client.conf`)
  `tls-version-min 1.2` wurde auf `tls-version-min 1.3` geändert. TLS 1.2 gilt als veraltet; TLS 1.3 bietet bessere Sicherheit und Performance.

---

### Verbesserungen

- **Healthchecks für beide Container hinzugefügt** (`docker-compose.yml`, `docker-compose-no-ui.yml`)
  - `openvpn`: Prüft via Bash `/dev/tcp` ob der Management-Port 2080 erreichbar ist. `start_period: 60s` gibt dem Container Zeit für die PKI-Generierung beim ersten Start.
  - `openvpn-ui`: HTTP-Check auf `localhost:8080` via `wget`. `start_period: 15s`.

- **`depends_on` Richtung korrigiert und auf `service_healthy` umgestellt** (`docker-compose.yml`)
  Zuvor hing `openvpn` von `openvpn-ui` ab — logisch umgekehrt. Jetzt wartet `openvpn-ui` auf `openvpn` mit `condition: service_healthy`, d.h. die UI startet erst wenn der VPN-Server den Healthcheck besteht.

- **`version`-Key aus Compose-Files entfernt** (`docker-compose.yml`, `docker-compose-no-ui.yml`)
  Das `version`-Feld ist ab Docker Compose v2 deprecated und wird ignoriert.

- **`.env` zu `.gitignore` hinzugefügt** (`.gitignore`)

---

### Bugfixes

- **Veralteten `--genkey`-Befehl korrigiert** (`docker-entrypoint.sh`)
  `openvpn --genkey --secret` ist seit OpenVPN 2.5 deprecated. Ersetzt durch `openvpn --genkey tls-auth`.

- **iptables ICMP-Regeln korrigiert** (`docker-entrypoint.sh`)
  `--icmp-type` erfordert das Match-Modul `-m icmp`. Ohne es wurde der ICMP-Type-Filter ignoriert und die Regel traf entweder den gesamten ICMP-Traffic oder gar nichts. Beide Regeln wurden um `-m icmp` ergänzt und `-j DROP` ans Ende verschoben (iptables-Konvention).

- **Alle Pfad-Variablen in `backup.sh` gequoted** (`backup.sh`)
  Variablen wie `$SERVER_ENV` und `$BACKUP_DIR` waren in `rm -rf`- und `cp`-Befehlen unquoted. Pfade mit Leerzeichen hätten falsche Verzeichnisse gelöscht oder kopiert.

---

### Dockerfile

- **Alpine-Version gepinnt**: `FROM alpine` → `FROM alpine:3.21`
  Unpinnte Base-Images sind nicht reproduzierbar; ein `docker build` zu unterschiedlichen Zeitpunkten kann unterschiedliche Images liefern.

- **`ADD` durch `COPY` ersetzt** für `openssl-easyrsa.cnf`
  `ADD` sollte nur für URL-Downloads oder tar-Extraktion verwendet werden. Für lokale Dateien ist `COPY` korrekt.

- **`ENTRYPOINT` auf Exec-Form umgestellt**
  `ENTRYPOINT ./docker-entrypoint.sh` (Shell-Form) wurde durch `ENTRYPOINT ["/opt/app/docker-entrypoint.sh"]` (Exec-Form) ersetzt. Die Shell-Form fängt Signale wie `SIGTERM` nicht weiter, was zu hängendem Shutdown-Verhalten führt.

---

### Sonstiges

- **Typo behoben**: `"Generating ertificate authority"` → `"Generating certificate authority"` (`docker-entrypoint.sh`)
- **Log-Level reduziert**: `verb 4` → `verb 3` in `server.conf` (Level 4 ist Debug-Output, für Produktion reicht Level 3)

---

## PKI-Migration

Zwei Änderungen wirken sich **nicht automatisch** auf eine bereits laufende Instanz aus und erfordern eine manuelle Aktion:

### 1. `tls-auth` aktivieren (ohne PKI-Neugenerierung)

Wenn du keine neue PKI generieren möchtest, kannst du `tls-auth` auch nachträglich aktivieren:

```bash
# Im laufenden openvpn-Container:
docker exec -it openvpn bash

# ta.key neu generieren (falls noch nicht vorhanden oder neu gewünscht)
openvpn --genkey tls-auth /etc/openvpn/pki/ta.key

# Container neu starten damit server.conf neu eingelesen wird
docker compose restart openvpn
```

Anschließend müssen **alle bestehenden Client-Configs (`.ovpn`)** neu generiert werden, da der neue `ta.key` eingebettet werden muss. Clients mit alten `.ovpn`-Dateien können sich danach nicht mehr verbinden.

### 2. RSA Key-Größe auf 4096 Bit (erfordert PKI-Neugenerierung)

Die neue Key-Größe greift erst bei einer frisch generierten PKI. Eine bestehende PKI kann nicht nachträglich auf 4096 Bit geändert werden.

> **Warnung:** Eine PKI-Neugenerierung macht alle bestehenden Client-Zertifikate ungültig. Alle Clients müssen danach neu ausgestellt werden.

```bash
# Backup der aktuellen PKI
./backup.sh -b . backup/pre-migration-$(date +%Y%m%d)

# Bestehende PKI löschen (löscht alle Zertifikate!)
rm -rf ./pki/*

# Container neu starten — Entrypoint generiert die PKI automatisch neu
docker compose down
docker compose up -d
```

Nach dem Neustart alle Client-Zertifikate über die OpenVPN-UI oder `bin/genclient.sh` neu ausstellen.

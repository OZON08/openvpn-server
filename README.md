# ozon08/openvpn-server

Fast Docker container with OpenVPN Server living inside.

> **Fork notice:** This repository is a fork of [d3vilh/openvpn-server](https://github.com/d3vilh/openvpn-server) by Mr. Philipp.
> It includes security hardening, updated dependencies, and improved Docker configuration.
> All original credits go to the upstream author. See [CHANGELOG.md](CHANGELOG.md) for a full list of changes made in this fork.

[![latest version](https://img.shields.io/github/v/release/ozon08/openvpn-server?color=%2344cc11&label=LATEST%20RELEASE&style=flat-square&logo=Github)](https://github.com/ozon08/openvpn-server/releases/latest)  [![Docker Image Version (tag latest semver)](https://img.shields.io/docker/v/ozon08/openvpn-server/latest?style=flat-square&logo=docker&logoColor=white&label=DOCKER%20IMAGE&color=2344cc11)](https://hub.docker.com/r/ozon08/openvpn-server) ![Docker Image Size (tag)](https://img.shields.io/docker/image-size/ozon08/openvpn-server/latest?logo=Docker&color=2344cc11&label=IMAGE%20SIZE&style=flat-square&logoColor=white)

[![latest version](https://img.shields.io/github/v/release/ozon08/openvpn-ui?color=%2344cc11&label=OpenVPN%20UI&style=flat-square&logo=Github)](https://github.com/ozon08/openvpn-ui) [![Docker Image Version (tag latest semver)](https://img.shields.io/docker/v/ozon08/openvpn-ui/latest?logo=docker&label=OpenVPN%20UI%20IMAGE&color=2344cc11&style=flat-square&logoColor=white)](https://hub.docker.com/r/ozon08/openvpn-ui)

## Important changes

### Release `v0.7.2`

#### Fixes

* With access rights per IP range (`config/access.conf`, since 0.7.0), the container became `unhealthy` after about two and a half hours. One finished process was left every two seconds until the process limit was reached. Existing connections kept running, but changed access rights no longer applied and `docker exec` failed.
* For servers without `openvpn-ui`: the QR code for 2FA was missing. `genclient.sh` and `oath-sec-gen.sh` now write it to `clients`, and they refuse a 2FA name that is already in use.

#### Upgrade notes

* From 0.7.0 or 0.7.1, only the image changes. Pull it and recreate the `openvpn` container, clients reconnect after a short interruption. Containers with `network_mode: service:openvpn` must be recreated together with `openvpn`.
* If you added `init: true` because of this problem, you can keep or remove it.
* From an earlier version, follow the notes of 0.7.1 and below.

### Release `v0.7.1`

#### Fixes

* For servers without `openvpn-ui`: `genclient.sh`, `revoke.sh` and `rmcert.sh` work now. They stopped at once before. See [CLI ways to manage the OpenVPN Server](#cli-ways-to-manage-the-openvpn-server).
* `backup.sh` left out `server.conf` and `.env`. A restore from an empty or wrong directory deleted data before it stopped, and it silently made certificates valid again that were revoked after the backup.

#### Upgrade notes

* **Get the new `backup.sh` from this repository and make a new backup.** The script is not part of the image.
* From 0.7.0, only the image changes. Pull it and recreate the `openvpn` container, clients reconnect after a short interruption. Containers with `network_mode: service:openvpn` must be recreated together with `openvpn`.
* From an earlier version, follow the notes of 0.7.0 and below.

### Release `v0.7.0`

#### New

* Access rights per IP range: clients of a range reach only the home network, or only the internet. The server applies changes within seconds and disconnects nobody. `openvpn-ui` 0.12 and newer have a page to choose them, see [Access rights per IP range](#access-rights-per-ip-range).

#### Upgrade notes

* Change the image tag from `ozon08/openvpn-server:0.6` to `ozon08/openvpn-server:0.7`. The tag `0.6` stays on 0.6.5 and gets no more security fixes.
* From 0.6.5, nothing else changes, and all clients keep their rights until you choose others. Pull the image and recreate the `openvpn` container, clients reconnect after a short interruption. Containers with `network_mode: service:openvpn` must be recreated together with `openvpn`.
* After going back to 0.6.5, the rights per range do not apply any more.
* From an earlier version, follow the notes of 0.6.5 and 0.6.4 below.

### Release `v0.6.5`

#### New

* The container writes the version of the image to `run/version` at each start. `openvpn-ui` 0.9.10 and newer show it on the start page.
* The tag `0.6` always points to the newest 0.6 release. The Compose files use it instead of `latest`.

#### Security

* The image is tested before each release. A nightly run looks for known vulnerabilities. Publishing the fixed images automatically is not switched on yet.

#### Upgrade notes

* From 0.6.4, only the image changes. Pull it and recreate the `openvpn` container, clients reconnect after a short interruption. Containers with `network_mode: service:openvpn` must be recreated together with `openvpn`.
* From an earlier version, follow the notes of 0.6.4 below.
* After going back to 0.6.4, `openvpn-ui` keeps showing 0.6.5 until you delete `run/version`.

### Release `v0.6.4`

#### Security

* The management interface moved from TCP port 2080 to the Unix socket `/etc/openvpn/run/mi.sock`. Add `./run:/etc/openvpn/run` to the `openvpn` service and update `openvpn` and `openvpn-ui` together. An older `openvpn-ui` cannot use the socket and opens `run` to GID 1000 when it starts. See [docs/management-unix-socket.md](docs/management-unix-socket.md).
* The container checks `server.conf` before OpenVPN starts, because `openvpn-ui` can write this file and OpenVPN starts as root. It refuses scripts, plugins and file paths outside the allowed places and names the line in `docker logs openvpn`. See [Custom scripts](#custom-scripts).
* 2FA: a certificate only works with its own 2FA name, and the name must match exactly. Before, the name acted as a search pattern, so the valid code of any user was enough.

#### Upgrade notes

* If `server.conf` uses scripts in other places, move them or `openvpn` will not start. See [Custom scripts](#custom-scripts).

* Without `privileged`, `/proc/sys` is read-only. A custom `up` script that calls `sysctl -w` now fails, and OpenVPN exits with a fatal error. Remove that call, because `sysctls` in the Compose file sets the value. See [Custom scripts](#custom-scripts).
* The line `sysctl: error setting key 'net.ipv4.ip_forward': Read-only file system` from the container start is harmless.
* Containers with `network_mode: service:openvpn` must be recreated together with `openvpn`. They also lose their network when the restart button of `openvpn-ui` restarts `openvpn`: they keep running with only `lo` until you restart them.
* A current `openvpn-ui` mounts only the paths it manages and needs no `docker.sock`. Its restart buttons rely on `restart: always` on both services. Replace `./:/etc/openvpn` as in the example below; `server.conf` must exist before the first start.
* The web user of `openvpn-ui` now uses UID and GID `61195`. Keep them free on the host and do not set `OPENVPN_MI_GID=61195`. The host user with UID 1000 loses direct access to `pki`, `clients`, `config`, `staticclients` and `db`.

### Release `v0.6.3`

#### Security

* `privileged: true` removed from the `openvpn` service in both Compose files — defense-in-depth against Linux kernel LPE bugs such as **[CVE-2026-31431 ("Copy Fail")](https://nvd.nist.gov/vuln/detail/CVE-2026-31431)**. The container now runs with `cap_add: NET_ADMIN`, a `/dev/net/tun` device mount and `net.ipv4.ip_forward` as a Compose sysctl. With privileged off, Docker's default seccomp/AppArmor profiles are active again and block the AF_ALG socket family used by the Copy Fail exploit.

> **Note:** This change does *not* patch Copy Fail — it only reduces the impact of an exploit from inside the container. The actual fix is on the **host kernel** (apply your distro's kernel update from May 2026 or later, or blacklist the `algif_aead` module).

### Release `v0.6.2`

#### New

* Bundled `bin/client-disconnect.sh` hook in the image for `openvpn-ui` v0.9.7+ session monitoring. Posts final byte counters and duration to `/api/v1/monitor/disconnect` via `X-Monitor-Token`. To enable, uncomment the `client-disconnect` line in `server.conf` and set `OPENVPN_UI_URL` / `OPENVPN_UI_HOOK_TOKEN` in the openvpn container environment.

#### Fixes

* EasyRSA failure on first start (`-noencys 3650` error) — `easy-rsa.vars` is volume-mounted, so CRLF is now stripped in `docker-entrypoint.sh` at copy time
* Healthcheck was reporting `unhealthy` despite a running container — `CMD-SHELL` uses Alpine's `ash`, which does not support `/dev/tcp/`. Switched to explicit `bash -c`
* `start_period` raised to `900s` to cover initial 4096-bit DH parameter generation on slow hardware
* Removed deprecated `version` key from `docker-compose-no-ui.yml`

### Release `v0.6.1`

* Fixed CRLF line endings in shell scripts causing `exec /opt/app/docker-entrypoint.sh: no such file or directory` on Linux
* Added `.gitattributes` to enforce LF line endings for all scripts and config files

### Release `v0.6`

#### Security

* `privileged: true` removed from `openvpn-ui` container — Docker socket mount is sufficient
* Admin credentials moved to `.env` file — no longer stored in `docker-compose.yml`
* Management interface now binds to `127.0.0.1` only instead of `0.0.0.0`
* `tls-auth pki/ta.key 0` added to `server.conf` — HMAC key is now enforced server-side
* RSA key size increased from 2048 to 4096 bit in `config/easy-rsa.vars`
* TLS minimum version raised from 1.2 to 1.3 in `config/client.conf`

> **Upgrading an existing installation?** See [CHANGELOG.md — PKI Migration](CHANGELOG.md#pki-migration) for instructions on activating `tls-auth` and the new key size without losing existing clients.

#### Improvements

* Healthchecks added to all containers in `docker-compose.yml` and `docker-compose-no-ui.yml`
* `openvpn-ui` now waits for `openvpn` to be healthy before starting (`condition: service_healthy`)
* `depends_on` direction corrected — `openvpn-ui` depends on `openvpn`, not the other way around
* `version` key removed from Compose files (deprecated since Docker Compose v2)
* `.env` added to `.gitignore`

#### Bugfixes

* Deprecated `openvpn --genkey --secret` replaced with `openvpn --genkey tls-auth` in `docker-entrypoint.sh`
* iptables ICMP rules fixed — added missing `-m icmp` match module in `docker-entrypoint.sh`
* All path variables in `backup.sh` properly quoted to handle paths with spaces
* Typo fixed: `"Generating ertificate authority"` → `"Generating certificate authority"` in `docker-entrypoint.sh`
* Log level reduced: `verb 4` → `verb 3` in `server.conf`

#### Dockerfile

* Base image pinned: `FROM alpine` → `FROM alpine:3.21`
* `ADD` replaced with `COPY` for `openssl-easyrsa.cnf`
* `ENTRYPOINT` changed from shell form to exec form for correct signal handling

---

### Release `v.0.5.1`

* Default OpenVPN Server configuration file has been moved from `/etc/openvpn/config` to `/etc/openvpn` directory.

### Release `v.0.4`

* Default Cipher for Server and Client configs is changed to `AES-256-GCM`
* **`ncp-ciphers`** option has been deprecated and replaced with **`data-ciphers`**
* 2FA support has been added

## Run this image

### Run image using a `docker-compose.yml` file

1. Clone the repo:

   ```shell
   git clone https://github.com/ozon08/openvpn-server
   ```

1. Create a `.env` file with your admin credentials (see [Credentials](#credentials)):

   ```shell
   cp .env.example .env
   ```

1. Start the containers:

   ```shell
   cd openvpn-server
   docker compose up -d
   ```

> **Note**: Before deploying, check the [Deployment Details](#container-deployment-details) section to configure all required variables.

For easy **OpenVPN Server** management install [**OpenVPN-UI**](https://github.com/ozon08/openvpn-ui).

### Software bill of materials

**Tags:** use `0.7` on servers. It moves to every 0.7 release and to rebuilds with security fixes. `0.7.2` stays on this version. It gets updated Alpine packages only while it is the newest version, so it gets no fixes after the next release. A tag with a date after the version never changes, so you can go back to it. It exists from the first rebuild of a version on. A nightly run in [openvpn-ui](https://github.com/OZON08/openvpn-ui#image-tags-and-security-updates) scans the image, and moves the tags only after the rebuilt image passed the tests. Your server does not update itself, so run `docker compose pull` and recreate the containers.

Every image built since `v0.6.4` has an SBOM in SPDX format and a provenance record attached. Show the package list with:

```shell
docker buildx imagetools inspect ozon08/openvpn-server:0.7 --format '{{ json .SBOM }}'
```

## Container deployment details

### Credentials

Admin credentials are stored in a `.env` file that is **not committed to Git**. Create it before the first start:

```shell
OPENVPN_ADMIN_USERNAME=admin
OPENVPN_ADMIN_PASSWORD=your-secure-password
```

> **Important:** Change the default password before exposing the UI to any network.
>
> **Note:** `openvpn-ui` reads `OPENVPN_ADMIN_PASSWORD` only when it creates the admin account. On an existing database, change the password in the UI as well.
>
> **Note:** With the mounts in the example below, `openvpn-ui` cannot see `.env`. If you still mount the whole directory as `/etc/openvpn`, a `.env` in it is visible inside that container, and the log page cannot read the log because `/var/log/openvpn` is missing.

### Docker-compose.yml

```yaml
---
services:
    openvpn:
       container_name: openvpn
       # To build your own image, uncomment the next line, comment "image:" and run "docker compose build"
       # build: .
       image: ozon08/openvpn-server:0.7
       ports:
          - "1194:1194/udp"   # openvpn UDP port
         # - "1194:1194/tcp"   # openvpn TCP port
       environment:
           TRUST_SUB: "10.0.70.0/24"
           GUEST_SUB: "10.0.71.0/24"
           HOME_SUB: "192.168.88.0/24"
           OPENVPN_MI_GID: "${OPENVPN_MI_GID:-61194}"
       volumes:
           - ./pki:/etc/openvpn/pki
           - ./clients:/etc/openvpn/clients
           - ./config:/etc/openvpn/config
           - ./staticclients:/etc/openvpn/staticclients
           - ./log:/var/log/openvpn
           - ./fw-rules.sh:/opt/app/fw-rules.sh:ro
           - ./checkpsw.sh:/opt/app/checkpsw.sh:ro
           - ./server.conf:/etc/openvpn/server.conf
           - ./run:/etc/openvpn/run
       cap_add:
           - NET_ADMIN
       devices:
           - /dev/net/tun:/dev/net/tun
       sysctls:
           net.ipv4.ip_forward: "1"
       restart: always
       healthcheck:
           test: ["CMD-SHELL", "test -S /etc/openvpn/run/mi.sock && pgrep openvpn >/dev/null"]
           interval: 30s
           timeout: 5s
           retries: 3
           start_period: 7200s

    openvpn-ui:
       container_name: openvpn-ui
       image: ozon08/openvpn-ui:0.13
       environment:
           - OPENVPN_ADMIN_USERNAME=${OPENVPN_ADMIN_USERNAME}
           - OPENVPN_ADMIN_PASSWORD=${OPENVPN_ADMIN_PASSWORD}
           - OPENVPN_MI_GID=${OPENVPN_MI_GID:-61194}
       ports:
           - "8080:8080/tcp"
       volumes:
           - ./server.conf:/etc/openvpn/server.conf
           - ./config:/etc/openvpn/config
           - ./clients:/etc/openvpn/clients
           - ./staticclients:/etc/openvpn/staticclients
           - ./pki:/etc/openvpn/pki
           - ./run:/etc/openvpn/run
           - ./log:/etc/openvpn/log:ro
           - ./log:/var/log/openvpn:ro
           - ./db:/opt/openvpn-ui/db
           - ./pki:/usr/share/easy-rsa/pki
       restart: always
       healthcheck:
           test: ["CMD", "wget", "-qO/dev/null", "http://localhost:8080"]
           interval: 30s
           timeout: 5s
           retries: 3
           start_period: 15s
       depends_on:
           openvpn:
               condition: service_healthy
```

**Where:**

* `TRUST_SUB` is Trusted subnet, from which OpenVPN server will assign IPs to trusted clients (default subnet for all clients)
* `GUEST_SUB` is Guest subnet for clients with internet access only
* `HOME_SUB` is subnet where the VPN server is located, through which you get internet access to the clients with MASQUERADE
* `fw-rules.sh` is a bash file with additional firewall rules you would like to apply during container start
* `checkpsw.sh` is a dummy bash script to use with `auth-user-pass-verify` option in `server.conf`. It is used to check user credentials against an external password DB, like LDAP, OATH, or MySQL. If you don't need this option, just leave it as is.

`docker_entrypoint.sh` will apply the following firewall rules:

```shell
IPT MASQ Chains:
MASQUERADE  all  --  10.0.70.0/24  anywhere
MASQUERADE  all  --  10.0.71.0/24  anywhere
IPT FWD Chains:
       0        0 DROP       icmp --  *      *       10.0.71.0/24  0.0.0.0/0  icmptype 8
       0        0 DROP       icmp --  *      *       10.0.71.0/24  0.0.0.0/0  icmptype 0
       0        0 DROP       all  --  *      *       10.0.71.0/24  192.168.88.0/24
```

Here is possible content of `fw-rules.sh` to apply additional rules:

```shell
iptables -A FORWARD -s 10.0.70.88 -d 10.0.70.77 -j DROP
iptables -A FORWARD -d 10.0.70.77 -s 10.0.70.88 -j DROP
```

#### Restrict the guest subnet

The default rules block `GUEST_SUB` only from `HOME_SUB`. Guests can still reach `TRUST_SUB`, the Docker network, and every service in the network namespace of the `openvpn` container, including containers with `network_mode: service:openvpn`. To allow only internet access and DNS on the server, add this to `fw-rules.sh`:

```shell
iptables -I FORWARD -s "$GUEST_SUB" -d 10.0.0.0/8 -j DROP
iptables -I FORWARD -s "$GUEST_SUB" -d 172.16.0.0/12 -j DROP
iptables -A INPUT -s "$GUEST_SUB" -p udp --dport 53 -j ACCEPT
iptables -A INPUT -s "$GUEST_SUB" -p tcp --dport 53 -j ACCEPT
iptables -A INPUT -s "$GUEST_SUB" -j DROP
```

These rules match the source address. They do not apply if a gateway client translates guest addresses with NAT before they reach the server. They also drop replies from guests to connections opened by trusted clients. The range right `internet` does the same for single ranges, without editing this file.

#### Access rights per IP range

`TRUST_SUB` and `GUEST_SUB` give rights to a whole network. The file `config/access.conf` restricts single ranges of addresses further. `openvpn-ui` 0.12 or newer writes it from its page "IP ranges". Without `openvpn-ui`, write it by hand:

```
# FIRST LAST RIGHT, separated by one blank
10.0.70.50 10.0.70.99 home
10.0.71.2 10.0.71.254 internet
```

| Right | Home network (`HOME_SUB`) | Internet | Other VPN clients | Services on the VPN server |
| --- | --- | --- | --- | --- |
| no line | rights of the network | rights of the network | yes | yes |
| `home` | yes | no | no | yes |
| `internet` | no | yes | no | only DNS on port 53 |

* The server looks at the file every 2 seconds. Changes also end open connections that are not allowed any more, but no client has to connect again.
* `run/access.state` shows what applies. If the file has an error, it names the line, and the last rights stay, also after a restart. If there are no earlier rights, OpenVPN does not start with a wrong file, because clients would have more access than intended. An empty file removes all restrictions, a missing one changes nothing.
* The rights only restrict. What `GUEST_SUB` or `fw-rules.sh` blocks stays blocked. For an exception, use `iptables -I` in `fw-rules.sh`, for example `iptables -I FORWARD -s 10.0.70.50 -d 203.0.113.5 -j ACCEPT`.
* Give clients of a restricted range a static IP. A client with a dynamic address has the rights of the range that its address happens to be in.
* `home` does not change the routes of a client. With `redirect-gateway`, it has no internet while it is connected, and public DNS servers do not answer.
* The home network can still open connections to all clients.
* The rights only cover IPv4 and the address of the client itself, not networks behind it (`iroute`). Without the VPN connection they do not apply. A proxy in the home network or on the server can still lead a `home` client to the internet.

#### Custom scripts

Scripts run with the rights of the container, not of the host:

* Without `privileged`, `/proc/sys` is read-only. Set kernel values with `sysctls` in the Compose file instead of `sysctl -w`.
* `server.conf` may only run `/opt/app/bin/client-disconnect.sh`, `/opt/app/bin/oath.sh`, and your own scripts mounted directly in `/etc/openvpn/` or `/opt/app/`, for example `up /etc/openvpn/up-script.sh`. Do not mount `./:/etc/openvpn` in `openvpn-ui`, it could change these scripts then.
* Only known settings of OpenVPN 2.7 that cannot run, load or write files are accepted; the list is in `bin/check-config.sh`. Settings for clients or Windows, `config`, `plugin`, `engine`, `providers`, `pkcs11-*` and `chroot` are refused, as is `setenv` other than `FORWARD_COMPATIBLE` and `UV_*`. Set variables for your scripts in the Compose file. Quotes must enclose a whole argument, and backslashes are refused. `log`, `status` and similar files must be in `/var/log/openvpn`, `/run`, `/tmp` or a directory below `/etc/openvpn` that `openvpn-ui` cannot write. The address pool `pki/ipp.txt` is moved to `run/ipp.txt` automatically.
* When the PKI is created, `config/easy-rsa.vars` may only hold lines like `set_var EASYRSA_REQ_ORG "value"`, without `$`, backticks, `\` or `/` in the value.
* If you need something that is refused, set `OPENVPN_SKIP_CONFIG_CHECK: "true"` on the `openvpn` service. Everyone who can change these files in `openvpn-ui` can then run commands as root in this container.
* OpenVPN reads `server.conf` when the container starts. `SIGHUP` does not load changes, restart the container instead.
* The 2FA name of a certificate is read from `pki/index.txt` when the container starts. Until the next restart, a new certificate works with any 2FA name that is not assigned to another certificate, and the log says so.
* OpenVPN exits if an `up` script returns an error. Only the exit status of the last command counts, so a failed `ip route add` earlier in the script does not stop the server.
* `fw-rules.sh` runs once at container start. Running it again by hand adds its rules a second time.
* A current `openvpn-ui` keeps lines you added to `server.conf` by hand, such as `up` or `client-disconnect`, when you save its form. Older versions rewrite the file from their stored values and lose them, so back up the file before updating from one.

<img src="https://github.com/d3vilh/raspberry-gateway/raw/master/images/OVPN_VLANs.png" alt="OpenVPN Subnets" width="700" border="1" />

Check the attached `docker-compose-no-ui.yml` file to run openvpn-server without the [OpenVPN UI](https://github.com/ozon08/openvpn-ui) container.

**Default EasyRSA** configuration can be changed in `~/openvpn-server/config/easy-rsa.vars` file:

```shell
set_var EASYRSA_DN           "org"
set_var EASYRSA_REQ_COUNTRY  "UA"
set_var EASYRSA_REQ_PROVINCE "KY"
set_var EASYRSA_REQ_CITY     "Kyiv"
set_var EASYRSA_REQ_ORG      "SweetHome"
set_var EASYRSA_REQ_EMAIL    "sweet@home.net"
set_var EASYRSA_REQ_OU       "MyOrganizationalUnit"
set_var EASYRSA_REQ_CN       "server"
set_var EASYRSA_KEY_SIZE     4096
set_var EASYRSA_CA_EXPIRE    3650
set_var EASYRSA_CERT_EXPIRE  825
set_var EASYRSA_CERT_RENEW   30
set_var EASYRSA_CRL_DAYS     180
```

> **Note:** Changes to `EASYRSA_KEY_SIZE` only take effect when generating a **new PKI**. Existing PKIs cannot be changed retroactively. See [CHANGELOG.md — PKI Migration](CHANGELOG.md#pki-migration) for upgrade instructions.

In the process of installation these vars will be copied to container volume `/etc/openvpn/pki/vars` and used during all EasyRSA operations.
You can update all these parameters later with OpenVPN UI on `Configuration > EasyRSA vars` page.

### Run with Docker

```shell
docker run --interactive --tty --rm \
  --name=openvpn \
  --cap-add=NET_ADMIN \
  --device=/dev/net/tun \
  --sysctl net.ipv4.ip_forward=1 \
  -p 1194:1194/udp \
  -e TRUST_SUB=10.0.70.0/24 \
  -e GUEST_SUB=10.0.71.0/24 \
  -e HOME_SUB=192.168.88.0/24 \
  -v ./pki:/etc/openvpn/pki \
  -v ./clients:/etc/openvpn/clients \
  -v ./config:/etc/openvpn/config \
  -v ./staticclients:/etc/openvpn/staticclients \
  -v ./log:/var/log/openvpn \
  -v ./fw-rules.sh:/opt/app/fw-rules.sh:ro \
  -v ./server.conf:/etc/openvpn/server.conf \
  -v ./run:/etc/openvpn/run \
  ozon08/openvpn-server:0.7
```

### Run the OpenVPN-UI image

```shell
docker run \
  -v ./server.conf:/etc/openvpn/server.conf \
  -v ./config:/etc/openvpn/config \
  -v ./clients:/etc/openvpn/clients \
  -v ./staticclients:/etc/openvpn/staticclients \
  -v ./pki:/etc/openvpn/pki \
  -v ./run:/etc/openvpn/run \
  -v ./log:/etc/openvpn/log:ro \
  -v ./log:/var/log/openvpn:ro \
  -v ./db:/opt/openvpn-ui/db \
  -v ./pki:/usr/share/easy-rsa/pki \
  --restart always \
  -e OPENVPN_ADMIN_USERNAME="${OPENVPN_ADMIN_USERNAME}" \
  -e OPENVPN_ADMIN_PASSWORD="${OPENVPN_ADMIN_PASSWORD}" \
  -p 8080:8080/tcp \
  ozon08/openvpn-ui:0.13
```

> Credentials are read from your shell environment. Make sure to `export` them or source your `.env` file first.

### Build image from scratch

1. Clone the repo:

   ```shell
   git clone https://github.com/ozon08/openvpn-server
   ```

1. Build the image:

   ```shell
   cd openvpn-server
   docker build --force-rm=true -t ozon08/openvpn-server .
   ```

## Configuration

The volume container will be initialised with included scripts to automatically generate everything you need on the first run:

* Diffie-Hellman parameters
* an EasyRSA CA key and certificate
* a new private key
* a self-certificate matching the private key for the OpenVPN server
* a TLS auth key for HMAC security (enforced on both server and client)

This setup uses `tun` mode, as the most compatible with a wide range of devices. Note that `tun` does not work on macOS (without special workarounds) and on Android (unless rooted).

The topology used is `subnet`, for the same reasons. `p2p`, for instance, does not work on Windows.

The server config specifies `push redirect-gateway def1 bypass-dhcp`, meaning that after establishing the VPN connection, all traffic will go through the VPN. This might cause problems if you use local DNS recursors which are not directly reachable, since you will try to reach them through the VPN and they might not answer. If that happens, use public DNS resolvers like those of OpenDNS (`208.67.222.222` and `208.67.220.220`) or Google (`8.8.4.4` and `8.8.8.8`).

### OpenVPN Server directory structure

All server and client configuration is located in the mounted Docker volume and can be easily tuned:

```shell
|-- server.conf           # OpenVPN Server configuration file
|-- .env                  # Admin credentials (not committed to Git)
|-- clients
|   |-- your_client1.ovpn
|-- config
|   |-- access.conf       # Optional access rights per IP range
|   |-- client.conf
|   |-- easy-rsa.vars
|-- db                    # Only with OpenVPN UI
|   |-- 2fa.key           # Encrypts the second factors in data.db
|   |-- data.db
|-- log
|   |-- openvpn.log
|-- pki
|   |-- ca.crt
|   |-- certs_by_serial
|   |   |-- your_client1_serial.pem
|   |-- crl.pem
|   |-- dh.pem
|   |-- index.txt
|   |-- issued
|   |   |-- server.crt
|   |   |-- your_client1.crt
|   |-- openssl-easyrsa.cnf
|   |-- private
|   |   |-- ca.key        # Can lie elsewhere, see below
|   |   |-- your_client1.key
|   |   |-- server.key
|   |-- renewed
|   |   |-- certs_by_serial
|   |   |-- private_by_serial
|   |   |-- reqs_by_serial
|   |-- reqs
|   |   |-- server.req
|   |   |-- your_client1.req
|   |-- revoked
|   |   |-- certs_by_serial
|   |   |-- private_by_serial
|   |   |-- reqs_by_serial
|   |-- safessl-easyrsa.cnf
|   |-- serial
|   |-- ta.key
|-- run                   # Written by the container
|   |-- access.state      # Access rights that apply
|   |-- ipp.txt           # Dynamic addresses of the clients
|   |-- mi.sock           # Management socket for OpenVPN UI
|   |-- version           # Version of this image
|-- staticclients         # Static client IP configuration files
```

### Where the CA key lies

Whoever has the key of the certificate authority (CA) can create valid certificates for your VPN at any time. This server creates the key at the first start in `pki/private/ca.key`. After that, it never reads it: OpenVPN only needs `pki/ca.crt`, the certificate and key of the server, and the revocation list. So you can move the key away, and the VPN keeps running with the same certificates and `.ovpn` files.

```mermaid
flowchart LR
    C[VPN clients] -->|UDP 1194| V
    B[Browser] -->|TCP 8080| UI
    subgraph host[Docker host]
        V[openvpn<br>this image]
        UI[openvpn-ui<br>web interface]
        P[(./pki<br>certificates, revocation list)]
        K1{{"1. CA key in ./pki"}}
        S[2. openvpn-signer<br>CA key in ./ca, no network]
        V --- P
        UI --- P
        P -.- K1
        UI <-->|"./run: Unix socket"| V
        UI -.->|Unix socket| S
    end
    subgraph zone[Machine in a protected zone]
        R[3. openvpn-signer<br>CA key in ./ca]
    end
    UI -.->|TLS 1.3| R
```

| Way | CA key | Needs |
| --- | --- | --- |
| 1. In the PKI | `pki/private/ca.key`, where `openvpn-ui` can read it | nothing, this is the default and stays supported |
| 2. In a container of its own | `ca/ca.key`, only the container `openvpn-signer` can read it | `openvpn-ui` 0.13 |
| 3. On another machine | on that machine, not on the VPN host | `openvpn-ui` 0.14, which is not released yet |

The Compose file of this repository uses way 1. [Where the CA key lies](https://github.com/OZON08/openvpn-ui#where-the-ca-key-lies) in `openvpn-ui` compares the three ways and describes how to change between them.

### Backup

`backup.sh` copies `config`, `db`, `pki`, `staticclients`, `clients`, `server.conf`, `.env`, `fw-rules.sh`, `checkpsw.sh` and `docker-compose.yml`. Copy other scripts of your own yourself. Run it in the directory above `openvpn-server`:

```shell
sudo ./openvpn-server/backup.sh -b openvpn-server backup/openvpn-server-1
```

* **Earlier versions of the script left out `server.conf` and `.env`.** Take the current one, and make a new backup.
* The backup contains private keys and passwords. Keep it in a safe place, not only on this server.
* `db/2fa.key` belongs to `db/data.db`. Without it, nobody can use their second factor for the login to `openvpn-ui` any more.
* If the CA key lies in [a container of its own](#where-the-ca-key-lies) on this host, the script also copies the key and its record from the directory `ca`. A restore never overwrites an existing `ca`, because the backup may lack the latest revocations.
* To restore, run the script with `-r` instead of `-b` and the same two directories, while the containers are stopped. It **deletes** the current directories first, also certificates and revocations that are newer than the backup. It lists certificates that were revoked since then and asks again, because they become valid. Revoke them after the restore.

### Update

1. Make a [backup](#backup).
1. Change the image tags in your `docker-compose.yml`. A tag such as `0.11` stays on its last version and gets no more security fixes.
1. Get the images and recreate the containers. The VPN is interrupted for a moment, and clients connect again by themselves:

   ```shell
   docker compose pull
   docker compose up -d
   ```

Containers with `network_mode: service:openvpn` must be recreated together with `openvpn`, for example with `docker compose up -d --force-recreate openvpn my-container`. Read the notes under [Important changes](#important-changes) and the [changelog of `openvpn-ui`](https://github.com/OZON08/openvpn-ui/blob/main/CHANGELOG.md) before.

### Generating .OVPN client profiles with [OpenVPN UI](https://github.com/ozon08/openvpn-ui)

You can access **OpenVPN UI** on its own port (*e.g. `http://localhost:8080`, change `localhost` to your public or private IPv4 address*). The default user and password are set via the `.env` file.

You can update the external client IP and port address anytime under `"Configuration > OpenVPN Client"` menu.

For this go to `"Configuration > OpenVPN Client"`:

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-ext_serv_ip1.png" alt="Configuration > Settings" width="350" border="1" />

And then update `"Connection Address"` and `"Connection Port"` fields with your external Internet IP and port.

To generate a new Client Certificate go to `"Certificates"`, then press `"Create Certificate"` button, enter the new VPN client name, complete all the rest of the fields and press `"Create"` to generate a new client certificate:

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-ext_serv_ip2.png" alt="Server Address" width="350" border="1" />  <img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-New_Client.png" alt="Create Certificate" width="350" border="1" />

To download the .OVPN client configuration file, press on the `Client Name` you just created:

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-New_Client_download.png" alt="download OVPN" width="350" border="1" />

Install the [Official OpenVPN client](https://openvpn.net/vpn-client/) on your client device.

Deliver the .OVPN profile to the client device and import it as a FILE, then connect with the new profile:

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Palm_import.png" alt="PalmTX Import" width="350" border="1" /> <img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Palm_connected.png" alt="PalmTX Connected" width="350" border="1" />

### Renew Certificates for client profiles

To renew a certificate, go to `"Certificates"` and press the `"Renew"` button for the client you would like to renew:

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Cert-Renew.01.png" alt="Renew OpenVPN Certificate" width="600" border="1" />

Right after this step a new certificate will be generated and it will appear as a new client profile with the same client name. At this point both client profiles will have the updated certificate when you try to download it.

Once you deliver the new client profile with the renewed certificate to your client, press `"Revoke"` for the old profile to revoke the old certificate — the old profile will be deleted from the list.

If you still want to keep the old certificate, press `"Revoke"` on the new profile instead — the old certificate will be rolled back and the new profile will be deleted.

Renewal will not affect active VPN connections. The old client will be disconnected only after you revoke the old certificate or it expires.

### Revoking .OVPN profiles

To prevent a client from using your VPN connection, revoke the client certificate. From then on, the server refuses every new connection with it, without a restart.
You can do it via OpenVPN UI `"Certificates"` menu, by pressing the `"Revoke"` amber button:

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Revoke.png" alt="Revoke Certificate" width="600" border="1" />

An open connection is not closed at once. To end it immediately, restart the service, which interrupts all clients for a moment. This can be done from the same `"Certificates"` page by pressing the Restart red button:

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Restart.png" alt="OpenVPN Restart" width="600" border="1" />

You can do the same from the `"Maintenance"` page.

To delete the certificate from the server, press the `"Remove"` button.

### OpenVPN client subnets — Guest and Home users

By default this OpenVPN server uses `server 10.0.70.0/24` as the **Trusted** subnet, from which all clients receive dynamic IPs and have full access to your **Private/Home** subnet as well as internet over VPN.

To share internet over VPN with specific **Guest** clients while restricting access to your **Private/Home** subnet, use the `route 10.0.71.0/24` option in `server.conf`.

<p align="center">
<img src="https://github.com/d3vilh/raspberry-gateway/blob/master/images/OVPN_VLANs.png" alt="OpenVPN Subnets" width="700" border="1" />
</p>

To assign a subnet policy to a specific client, choose a static IP address when you create the certificate on the `"Certificates"` page of `openvpn-ui`, or change it there later with the button `"Change IP"`. Named [IP ranges](https://github.com/OZON08/openvpn-ui#ip-ranges) help to pick a free one.

> By default all clients have full access, so you don't need to configure a static IP for your own devices — they will always land in the **Trusted** subnet.

### CLI ways to manage the OpenVPN Server

These commands are for servers **without OpenVPN UI**. With it, use its web interface: the commands stop with a hint, because OpenVPN UI could not read files that root creates. They also stop if the CA key is not in `pki`. In version 0.7.0 and earlier, they do not work.

**Create** a client. This writes `clients/NAME.ovpn`. Check `remote` in `config/client.conf` before, it must have the public address of your server:

```shell
sudo docker exec openvpn bash /opt/app/bin/genclient.sh NAME
```

To protect the key of the client with a password, add the address `dynamic.pool` and the password: `genclient.sh NAME dynamic.pool 'PASSWORD'`. The password then stays in the history of your shell.

To ask a client for a **code from an authenticator app** as well, choose a 2FA name that no other client uses. The command also writes the QR code `clients/NAME.png`. It holds the secret, so delete it after the client has scanned it:

```shell
sudo docker exec -e TFA_NAME=anna@example.org openvpn bash /opt/app/bin/genclient.sh NAME
```

For a client that already exists without a 2FA name, `oath-sec-gen.sh TFA_NAME` in the same directory creates only the secret and `clients/TFA_NAME.png`. The server asks for the code after you remove the `#` in front of `auth-user-pass-verify /opt/app/bin/oath.sh via-file` in `server.conf` and restart the container. **It then asks every client.** Each profile also needs the line `auth-user-pass`: the client logs in with the 2FA name, and with the code as the password.

**Revoke** a client, with all of its certificates. The server refuses new connections at once. To end an open one, restart the container:

```shell
sudo docker exec openvpn bash /opt/app/bin/revoke.sh NAME
```

**Remove** a revoked client. This deletes its files, and the name can be used again. The revocation stays in force:

```shell
sudo docker exec openvpn bash /opt/app/bin/rmcert.sh NAME
```

**Restart** the OpenVPN container:

```shell
sudo docker restart openvpn
```

To define a static IP, go to the `~/openvpn/staticclients` directory and create a text file named after your client. Insert `ifconfig-push` with the desired static IP and mask:

```shell
cat > ~/openvpn/staticclients/Slava <<'EOF'
ifconfig-push 10.0.71.2 255.255.255.0
push "route-gateway 10.0.71.1"
EOF
```

> The second line is needed for every address outside the `server` network. Without it, the client connects but cannot reach the gateway `10.0.70.1`, sets no routes, and **its traffic does not use the VPN**. Leave the line out for addresses in `10.0.70.0/24`.

> By default all clients have full access, so you don't need to configure static IPs for your own devices.

### Screenshots of managing OpenVPN Server with OpenVPN UI

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Login.png" alt="OpenVPN-UI Login screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Home.png" alt="OpenVPN-UI Home screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Monitor.png" alt="OpenVPN-UI Monitor with active and recent sessions" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Certs.png" alt="OpenVPN-UI Certificates screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Create-Cert.png" alt="OpenVPN-UI Create Certificate screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Certs-Details-Expire.png" alt="OpenVPN-UI Expire Certificate details" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Certs-Details_OK.png" alt="OpenVPN-UI OK Certificate details" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Ranges.png" alt="OpenVPN-UI IP ranges screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-EasyRsaVars.png" alt="OpenVPN-UI EasyRSA vars screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-EasyRsaVars-View.png" alt="OpenVPN-UI EasyRSA vars config view screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Maintenance.png" alt="OpenVPN-UI Maintenance screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Signer.png" alt="OpenVPN-UI Maintenance screen with the CA key in a container of its own" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Server-config.png" alt="OpenVPN-UI Server Configuration screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Server-config-edit.png" alt="OpenVPN-UI Server Configuration edit screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-ClientConf.png" alt="OpenVPN-UI Client Configuration screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Config.png" alt="OpenVPN-UI Configuration screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Profile.png" alt="OpenVPN-UI User Profile" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-TwoFactor.png" alt="OpenVPN-UI two-factor authentication screen" width="1000" border="1" />

<img src="https://github.com/ozon08/openvpn-ui/blob/main/docs/images/OpenVPN-UI-Logs.png" alt="OpenVPN-UI Logs screen" width="1000" border="1" />

[![Buy Me A Coffee](https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png)](https://www.buymeacoffee.com/ozon)

## Contributing

Help is welcome, see [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems as described in [SECURITY.md](SECURITY.md).

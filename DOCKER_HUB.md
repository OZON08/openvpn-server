# ozon08/openvpn-server

Fast Docker container with OpenVPN Server living inside.

> Forked from [d3vilh/openvpn-server](https://github.com/d3vilh/openvpn-server) with security hardening, updated dependencies, and improved Docker configuration.

## Quick Start

```shell
git clone https://github.com/ozon08/openvpn-server
cd openvpn-server
cp .env.example .env        # add your admin credentials
docker compose up -d
```

## Environment variables

| Variable | Description |
| --- | --- |
| `TRUST_SUB` | Trusted subnet — full access to home network and internet (default: `10.0.70.0/24`) |
| `GUEST_SUB` | Guest subnet — internet only, no access to home network (default: `10.0.71.0/24`) |
| `HOME_SUB` | Your home/private subnet (default: `192.168.88.0/24`) |
| `OPENVPN_MI_GID` | Group with access to the management socket, same value on both services (default: `61194`) |

Admin credentials (`OPENVPN_ADMIN_USERNAME`, `OPENVPN_ADMIN_PASSWORD`) are stored in a `.env` file — never hardcoded in `docker-compose.yml`.

## Volumes

| Path | Description |
| --- | --- |
| `./pki` | PKI certificates and keys |
| `./clients` | Generated `.ovpn` client profiles |
| `./config` | EasyRSA vars and client config template |
| `./staticclients` | Static IP assignments per client |
| `./db` | Database and key of OpenVPN UI, back up both |
| `./log` | OpenVPN log files |
| `./server.conf` | OpenVPN server configuration |
| `./run` | Management socket, version of this image and active access rights, shared with OpenVPN UI |

## Security highlights

- `privileged: true` removed from the openvpn container — Docker's default seccomp/AppArmor profiles are active, restricting dangerous syscalls (defense-in-depth vs. CVE-2026-31431 / Copy Fail and similar kernel LPEs)
- Optional access rights per IP range: clients reach only the home network, or only the internet
- The CA key can lie in a container of its own, where the web interface cannot read it, see [Where the CA key lies](https://github.com/ozon08/openvpn-server#where-the-ca-key-lies)
- `tls-auth` enforced server-side — packets without valid HMAC are dropped
- Management interface uses a Unix socket in a restricted directory, no TCP port
- No `privileged` mode for either container
- RSA key size 4096 bit
- TLS minimum version 1.3 for clients
- Admin credentials stored in `.env`, excluded from Git

## Image tags

| Tag | Description |
| --- | --- |
| `0.7` | Newest 0.7 release, recommended for servers |
| `latest`, `0.7.x` | Releases for amd64, arm64 and arm/v7, built from a Git tag |
| `dev` | Current `main` branch for amd64, not for production |

## Ports

| Port | Protocol | Description |
| --- | --- | --- |
| `1194` | UDP | OpenVPN |
| `8080` | TCP | OpenVPN UI (optional) |

## Links

- [GitHub Repository](https://github.com/ozon08/openvpn-server)
- [OpenVPN UI](https://github.com/ozon08/openvpn-ui)
- [Changelog](https://github.com/ozon08/openvpn-server/blob/main/CHANGELOG.md)
- [PKI Migration Guide](https://github.com/ozon08/openvpn-server/blob/main/CHANGELOG.md#pki-migration)

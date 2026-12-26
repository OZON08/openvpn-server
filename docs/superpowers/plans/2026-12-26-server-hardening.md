# Server Hardening Implementation Plan

**Goal:** Close the findings of the security check of 2026-12-26 in this repository.

**Architecture:** `openvpn-ui` can write `server.conf`, `config`, `clients`, `staticclients` and `pki`.
The entrypoint therefore copies `server.conf` to a root-only file, checks the copy and starts OpenVPN
from it, so a later change or `SIGHUP` cannot bypass the check.

**Spec:** findings listed in `CHANGELOG.md`, v0.6.4.

## Global Constraints

- Existing setups with `up /etc/openvpn/<script>` and `/opt/app/bin/client-disconnect.sh` keep working.
- The 2FA form of `openvpn-ui` writes `script-security 2` and `auth-user-pass-verify /opt/app/bin/oath.sh via-file`. Both stay valid.
- Setups that need more can turn the check off with `OPENVPN_SKIP_CONFIG_CHECK=true`, set in Compose and not in the UI.

## Tasks

- [x] **Base image:** `alpine:3.25`, drop `bind-tools` (`Dockerfile`).
- [x] **2FA:** `bin/oath.sh` matches the name exactly and refuses names that belong to another certificate.
  The entrypoint writes the pairs of certificate and 2FA name from `pki/index.txt`, because `nobody` cannot read that file.
- [x] **Config check:** `bin/check-config.sh FILE` exits 1 and names each line it refuses.
- [x] **EasyRSA vars:** `bin/check-vars.sh FILE` accepts only plain `set_var` lines, checked when the PKI is created.
- [x] **Tests:** `tests/run.sh IMAGE` runs `tests/container.sh` in a throwaway container.
- [x] **Docs:** `README.md`, `CHANGELOG.md`, `docs/management-unix-socket.md`.

## Review Focus

- Quoting, `--up`, `setenv opt up`, Windows line endings and overlong lines must not hide a directive.
- `setenv PATH` must not redirect commands of an allowed script.
- `log` and `status` must not overwrite a script, also not through a symlink.
- Inline key blocks and comments must not be refused.
- Certificates created after the start are not in the 2FA list yet and must still connect.

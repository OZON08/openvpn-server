#!/bin/sh
# 2FA check with oathtool, based on the draft by d3vilh/openvpn-server.
# server.conf: auth-user-pass-verify /opt/app/bin/oath.sh via-file
OATH_SECRETS=/etc/openvpn/clients/oath.secrets # name:secret
NAMES=/opt/app/state/2fa-names                 # certificate<TAB>2FA name, written at container start
LOG_FILE=/var/log/openvpn/oath.log

user=$(sed -n 1p "$1")
pass=$(sed -n 2p "$1")

log() { echo "$(date) - $*" | tee -a "$LOG_FILE"; }
deny() { log "2FA authentication failed for user $user: $1"; exit 1; }

log "2FA authentication attempt for user $user"
[ -n "$user" ] && [ -n "$pass" ] || deny "name or code missing"

# A certificate only works with its own 2FA name. Neither is listed for certificates
# created after the container started, or without a 2FA name in openvpn-ui.
binding=$(CERT="$common_name" LOGIN="$user" awk -F '\t' '
    { cert = $1 == ENVIRON["CERT"]; login = tolower($2) == tolower(ENVIRON["LOGIN"]) }
    cert && login { match_found = 1 }
    cert || login { known = 1 }
    END { print match_found ? "ok" : known ? "mismatch" : "unknown" }' "$NAMES") || deny "$NAMES is not readable"
[ "$binding" != mismatch ] || deny "name does not belong to certificate $common_name"
[ "$binding" = ok ] || log "certificate $common_name has no known 2FA name, restart the container to update the list"

# The name is compared as plain text, it must not act as a pattern
secret=$(LOGIN="$user" awk -F : 'tolower($1) == tolower(ENVIRON["LOGIN"]) { print $2; exit }' "$OATH_SECRETS" | tr -d '[:space:]')
[ -n "$secret" ] || deny "no secret found"

code=$(oathtool --totp -- "$secret")
[ -n "$code" ] && [ "$code" = "$pass" ] || deny "wrong code"
echo "OK"

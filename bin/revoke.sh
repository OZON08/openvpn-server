#!/bin/bash
# Revokes all certificates of a client, also former ones: revoke.sh NAME
. "$(dirname "$0")/pki.sh"
ISSUED=$EASYRSA_PKI/issued/$NAME.crt
RENEWED=$EASYRSA_PKI/renewed/issued/$NAME.crt
EXPIRED=$EASYRSA_PKI/expired/$NAME.crt

[ $# = 1 ] || die 'Only the name of the client is needed. All of its certificates are revoked.'
[ -e "$ISSUED" ] || [ -e "$RENEWED" ] || [ -e "$EXPIRED" ] || die "$NAME has no certificate that can be revoked"
[ ! -e "$ISSUED" ] || ! openssl x509 -in "$ISSUED" -noout -ext extendedKeyUsage | grep -q Server ||
    die "$NAME is a server. Without its certificate, no client can connect."
need_ca
for file in "$ISSUED" "$RENEWED" "$EXPIRED"; do
    [ ! -e "$file" ] || [ -n "$(serial_of "$file")" ] || die "$file cannot be read, nothing was changed"
done

listed() { openssl crl -in "$CRL" -noout -text | sed -n 's/^ *Serial Number: //p'; }

# The new list only has the serials of index.txt. No earlier revocation may get lost.
for serial in $(listed); do
    grep -q "^R.*"$'\t'"$serial"$'\t' "$INDEX" ||
        die "The revoked serial $serial is missing in index.txt. Use the web interface of openvpn-ui 0.12.1 or newer, which adds it."
done

SERIALS=()
revoke() { # command, certificate file
    [ -e "$2" ] || return 0
    local serial details
    serial=$(serial_of "$2")
    SERIALS+=("$serial")
    details=$(sed -n "/\t$serial\t/ s|.*\(/name=.*\)|\1|p" "$INDEX")
    # easyrsa compares the record with the certificate, which does not have these details
    [ -z "$details" ] || sed -i "/\t$serial\t/ s|/name=.*||" "$INDEX"
    "$EASYRSA" "$1" "$NAME" || true # the check below shows it
    annotate "$serial" "$details"
}
# A failure must not keep the others valid
revoke revoke-expired "$EXPIRED" || true
revoke revoke-renewed "$RENEWED" || true
revoke revoke-issued "$ISSUED" || true
"$EASYRSA" gen-crl
chmod o+r "$CRL" # OpenVPN reads it as nobody
rm -f "$PROFILE"
# OpenVPN only knows the list, so this decides whether the client is locked out
VALID=$({ records | sed -n 's/^V //p'; printf '%s\n' "${SERIALS[@]}"; } | sort -u | grep -vxF -f <(listed) | xargs)
[ -z "$VALID" ] || die "$NAME can still connect. Certificates with these serials could not be revoked: $VALID"
echo "Revoked $NAME. New connections are refused from now on. To end an open one, restart the container openvpn."

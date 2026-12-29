#!/bin/bash
# Tests for bin/genclient.sh, bin/revoke.sh and bin/rmcert.sh with a real PKI, started by run.sh
FAILED=0
OPENVPN_DIR=/etc/openvpn
export EASYRSA_PKI=$OPENVPN_DIR/pki EASYRSA_BATCH=1
EASYRSA=/usr/share/easy-rsa/easyrsa
OUT=/tmp/output

report() { # name, expected, actual
    [ "$2" = "$3" ] && echo "ok    $1" || { echo "FAIL  $1 (expected $2, got $3)"; FAILED=1; }
}
run() { # done|refused, name, script, arguments
    local want=$1 name=$2 got=done; shift 2
    bash "/opt/app/bin/$1.sh" "${@:2}" > "$OUT" 2>&1 || got=refused
    report "$name" "$want" "$got"
    [ "$want" = "$got" ] || tail -5 "$OUT"
}
usable() { # certificate file: "yes" unless the revocation list has it
    openssl verify -crl_check -CAfile "$EASYRSA_PKI/ca.crt" -CRLfile "$EASYRSA_PKI/crl.pem" "$1" > /dev/null 2>&1 && echo yes || echo no
}
part() { sed -n "/<$2>/,/<\/$2>/p" "$OPENVPN_DIR/clients/$1.ovpn" | sed '1d;$d'; } # client, tag
record() { grep "/CN=$1/" "$EASYRSA_PKI/index.txt" | tail -1; }
key_of() { openssl pkey -pubout "$@" 2> /dev/null; }
state() { cat "$EASYRSA_PKI/index.txt" "$EASYRSA_PKI/crl.pem" | sha256sum; find "$EASYRSA_PKI" "$OPENVPN_DIR/clients" -type f | sort | sha256sum; }

mkdir -p "$OPENVPN_DIR"/{clients,config,staticclients}
printf 'client\nremote vpn.example.org 1194\n' > "$OPENVPN_DIR/config/client.conf"
echo 'tls-auth pki/ta.key 0' > "$OPENVPN_DIR/server.conf"
{
    "$EASYRSA" init-pki
    printf 'set_var EASYRSA_ALGO "ec"\nset_var EASYRSA_DN "org"\nset_var EASYRSA_REQ_EMAIL "vpn@example.org"\nset_var EASYRSA_CERT_EXPIRE 100\n' > "$EASYRSA_PKI/vars"
    "$EASYRSA" build-ca nopass
    "$EASYRSA" gen-req server nopass
    "$EASYRSA" sign-req server server
    openvpn --genkey tls-auth "$EASYRSA_PKI/ta.key"
    "$EASYRSA" gen-crl
} > /dev/null 2>&1

# Create
run done "create a client" genclient anna
part anna cert > /tmp/anna.crt
part anna key > /tmp/anna.key
report "profile: certificate is usable" yes "$(usable /tmp/anna.crt)"
report "profile: key belongs to it" "$(openssl x509 -in /tmp/anna.crt -noout -pubkey)" "$(key_of -in /tmp/anna.key)"
report "profile: authority" "$(cat "$EASYRSA_PKI/ca.crt")" "$(part anna ca)"
report "profile: TLS key" "$(cat "$EASYRSA_PKI/ta.key")" "$(part anna tls-auth)"
report "profile: settings" 1 "$(grep -c '^remote vpn.example.org 1194$' "$OPENVPN_DIR/clients/anna.ovpn")"
report "profile: only for its owner" 600 "$(stat -c %a "$OPENVPN_DIR/clients/anna.ovpn")"
report "record for openvpn-ui" "/name=anna/LocalIP=dynamic.pool/2FAName=none" "/name=$(record anna | sed 's|.*/name=||')"
report "days from easy-rsa.vars" yes "$(openssl x509 -in /tmp/anna.crt -noout -checkend $((99 * 86400)) > /dev/null && ! openssl x509 -in /tmp/anna.crt -noout -checkend $((101 * 86400)) > /dev/null && echo yes)"

echo 'tls-crypt pki/ta.key' > "$OPENVPN_DIR/server.conf"
run done "create a client with address and password" genclient ben 10.0.70.9 'pass word$1'
part ben key > /tmp/ben.key
report "password protects the key" "$(openssl x509 -in "$EASYRSA_PKI/issued/ben.crt" -noout -pubkey)" "$(key_of -in /tmp/ben.key -passin 'pass:pass word$1')"
report "no key without the password" "" "$(key_of -in /tmp/ben.key -passin pass:wrong)"
report "password is not shown" 0 "$(grep -c 'pass word' "$OUT")"
report "address in the record" 1 "$(record ben | grep -c '/LocalIP=10.0.70.9/')"
report "profile: tls-crypt" "$(cat "$EASYRSA_PKI/ta.key")" "$(part ben tls-crypt)"

TFA_NAME=carl@example.org run done "create a client with 2FA" genclient carl
report "2FA name in the record" 1 "$(record carl | grep -c '/2FAName=carl@example.org$')"
mkdir -p /opt/app/state; printf 'carl\tcarl@example.org\n' > /opt/app/state/2fa-names
mkdir -p /var/log/openvpn
login() { # certificate, 2FA name: tries the code of the secret that the last command showed
    printf '%s\n%s\n' "$2" "$(oathtool --totp -b "$(sed -n 's/.*secret=\([A-Z2-7]*\).*/\1/p' "$OUT")")" > /tmp/pass
    common_name=$1 sh /opt/app/bin/oath.sh /tmp/pass > /dev/null 2>&1 && echo accept || echo refuse
}
picture() { echo "$(head -c 4 "$OPENVPN_DIR/clients/$1.png" | tail -c 3) $(stat -c %a "$OPENVPN_DIR/clients/$1.png")"; }
report "2FA code of the shown secret" accept "$(login carl carl@example.org)"
report "QR code, only for its owner" "PNG 600" "$(picture carl)"

run done "create a second factor alone" oath-sec-gen eve@example.org
report "2FA code of this secret" accept "$(login eve eve@example.org)"
report "QR code of this secret" "PNG 600" "$(picture eve@example.org)"
SECRETS=$(cat "$OPENVPN_DIR/clients/oath.secrets")
run refused "2FA name that exists" oath-sec-gen EVE@example.org
run refused "no 2FA name" oath-sec-gen
run refused "path as 2FA name" oath-sec-gen ../eve
run refused "2FA name with a colon" oath-sec-gen eve:x
TFA_NAME=carl@example.org run refused "create a client with the 2FA name of another" genclient carla
report "no certificate for it" "" "$(record carla)"
report "2FA secrets stay" "$SECRETS" "$(cat "$OPENVPN_DIR/clients/oath.secrets")"

BEFORE=$(state)
run refused "name that exists" genclient anna
run refused "no name" genclient
run refused "path as name" genclient ../anna
run refused "option as name" genclient --help
run refused "pattern as name" genclient '.*'
run refused "line break in the name" genclient $'dora\nanna'
run refused "text as address" genclient dora '10.0.70.9/x'
run refused "revoke: no name" revoke
run refused "revoke: unknown client" revoke dora
run refused "revoke: pattern as name" revoke 'a..a'
run refused "revoke: certificate of the server" revoke server
run refused "revoke: two arguments" revoke anna 1234
run refused "remove: client is not revoked" rmcert anna
run refused "remove: unknown client" rmcert dora
report "a refused command changes nothing" "$BEFORE" "$(state)"

# Revoke, also with a name that is part of another one
run done "create another client" genclient anna2
run done "revoke" revoke anna
report "revoked certificate is not usable" no "$(usable /tmp/anna.crt)"
report "others stay usable" "yes yes yes" "$(for name in anna2 ben server; do usable "$EASYRSA_PKI/issued/$name.crt"; done | xargs)"
report "record keeps its details" "R /name=anna/LocalIP=dynamic.pool/2FAName=none" "$(record anna | cut -c1) /name=$(record anna | sed 's|.*/name=||')"
report "revocation list is readable for OpenVPN" 4 "$(stat -c %a "$EASYRSA_PKI/crl.pem" | cut -c3)"
report "profile is gone" no "$([ -e "$OPENVPN_DIR/clients/anna.ovpn" ] && echo yes || echo no)"

# A renewal leaves two valid certificates
cp "$EASYRSA_PKI/issued/ben.crt" /tmp/ben-former.crt
"$EASYRSA" renew ben > /dev/null 2>&1
sed -i '$ s|$|/name=ben/LocalIP=10.0.70.9/2FAName=none|' "$EASYRSA_PKI/index.txt"
cp "$EASYRSA_PKI/issued/ben.crt" /tmp/ben.crt
report "both certificates after a renewal" "yes yes" "$(usable /tmp/ben-former.crt) $(usable /tmp/ben.crt)"
sed -i '/CN=ben\// s|2FAName=none|2FAName=A\&B C|' "$EASYRSA_PKI/index.txt"
run done "revoke a renewed client" revoke ben
report "details with special characters stay" 2 "$(grep -c '^R.*/CN=ben/.*/name=ben/LocalIP=10.0.70.9/2FAName=A&B C$' "$EASYRSA_PKI/index.txt")"
report "both certificates are revoked" "no no" "$(usable /tmp/ben-former.crt) $(usable /tmp/ben.crt)"

# A certificate that easyrsa no longer has under its name must not be overlooked
run done "create a client that expires" genclient finn
cp "$EASYRSA_PKI/issued/finn.crt" /tmp/finn-expired.crt
"$EASYRSA" expire finn > /dev/null 2>&1
"$EASYRSA" sign-req client finn > /dev/null 2>&1
cp "$EASYRSA_PKI/issued/finn.crt" /tmp/finn.crt
report "both certificates before" "yes yes" "$(usable /tmp/finn-expired.crt) $(usable /tmp/finn.crt)"
run done "revoke a client with a moved certificate" revoke finn
report "the moved one is revoked too" "no no" "$(usable /tmp/finn-expired.crt) $(usable /tmp/finn.crt)"
run done "create a client with a lost certificate" genclient gina
rm "$EASYRSA_PKI/issued/gina.crt"
"$EASYRSA" sign-req client gina > /dev/null 2>&1
run refused "one certificate cannot be found" revoke gina
report "names its serial" 1 "$(grep -c "ERROR.*$(sed -n '/CN=gina\//p' "$EASYRSA_PKI/index.txt" | head -1 | cut -f 4)" "$OUT")"
report "the other one is revoked" no "$(usable "$(find "$EASYRSA_PKI/revoked" -name "$(sed -n '/CN=gina\//p' "$EASYRSA_PKI/index.txt" | tail -1 | cut -f 4).crt")")"

run done "create a client without a record" genclient hugo
SERIAL=$(openssl x509 -in "$EASYRSA_PKI/issued/hugo.crt" -noout -serial | cut -d = -f 2)
sed -i "/$SERIAL/d" "$EASYRSA_PKI/index.txt"
touch "$EASYRSA_PKI/revoked/certs_by_serial/$SERIAL.crt" # easyrsa refuses to overwrite it
run refused "easyrsa fails and there is no record" revoke hugo
report "names the serial that is not in the list" 1 "$(grep -c "ERROR.*$SERIAL" "$OUT")"
report "it is still usable" yes "$(usable "$EASYRSA_PKI/issued/hugo.crt")"

run done "create a client with a damaged certificate" genclient ina
echo damaged > "$EASYRSA_PKI/issued/ina.crt"
BEFORE=$(state)
run refused "certificate cannot be read" revoke ina
report "records of other clients stay" "$BEFORE" "$(state)"

# Remove: must never lift a revocation
run done "remove" rmcert anna
run refused "remove twice" rmcert anna
run done "revoke with 2FA" revoke carl
run done "remove with 2FA" rmcert carl
report "2FA secret is gone" 0 "$(grep -c carl "$OPENVPN_DIR/clients/oath.secrets")"
report "QR code is gone" no "$([ -e "$OPENVPN_DIR/clients/carl.png" ] && echo yes || echo no)"
report "2FA secret of others stays" 1 "$(grep -c '^eve@example.org:' "$OPENVPN_DIR/clients/oath.secrets")"
run done "same name again" genclient anna
run done "revoke the second one" revoke anna
report "removed client stays revoked" no "$(usable /tmp/anna.crt)"
report "openvpn-ui hides the removed one only" "1 1" "$(grep '/CN=anna/' "$EASYRSA_PKI/index.txt" | grep -c '/removed=1$') $(grep '/CN=anna/' "$EASYRSA_PKI/index.txt" | grep -vc '/removed=1$')"

# States in which signing here would do harm
cp "$EASYRSA_PKI/index.txt" /tmp/index
sed -i '/CN=ben\//d' "$EASYRSA_PKI/index.txt"
BEFORE=$(state)
run refused "revocations are missing in index.txt" revoke anna2
report "earlier revocations stay" "$BEFORE" "$(state)"
cat /tmp/index > "$EASYRSA_PKI/index.txt"
mv "$EASYRSA_PKI/private/ca.key" /tmp/ca.key
run refused "CA key is elsewhere: create" genclient emil
report "says why" 1 "$(grep -c 'openvpn-ui' "$OUT")"
run refused "CA key is elsewhere: revoke" revoke anna2
mv /tmp/ca.key "$EASYRSA_PKI/private/ca.key"
report "nothing is left of the refused client" 0 "$(find "$EASYRSA_PKI" -name 'emil*' | wc -l)"

# With openvpn-ui, its group owns the files. It could not read files that root creates.
chgrp -R 61195 "$EASYRSA_PKI" "$OPENVPN_DIR/clients"
chmod -R g+rwX "$EASYRSA_PKI" "$OPENVPN_DIR/clients"
run refused "root beside openvpn-ui" genclient emil
report "names the user" 1 "$(grep -c 'docker exec -u 61195:61195' "$OUT")"
adduser -D -H -u 61195 -s /bin/bash openvpn-ui
as_ui() { su openvpn-ui -c "bash /opt/app/bin/$1.sh $2" > "$OUT" 2>&1 && echo done || { cat "$OUT" >&2; echo refused; }; }
report "create as the user of openvpn-ui" done "$(as_ui genclient emil)"
report "revoke as the user of openvpn-ui" done "$(as_ui revoke emil)"
report "remove as the user of openvpn-ui" done "$(as_ui rmcert emil)"

exit $FAILED

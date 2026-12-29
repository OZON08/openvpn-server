#!/bin/bash
# Shared by genclient.sh, revoke.sh and rmcert.sh: works on the mounted PKI of the server
set -e
OPENVPN_DIR=/etc/openvpn
export EASYRSA_PKI=$OPENVPN_DIR/pki EASYRSA_BATCH=1
EASYRSA=/usr/share/easy-rsa/easyrsa
INDEX=$EASYRSA_PKI/index.txt
CRL=$EASYRSA_PKI/crl.pem
OATH_SECRETS=$OPENVPN_DIR/clients/oath.secrets
NAME=$1
PROFILE=$OPENVPN_DIR/clients/$NAME.ovpn

die() { echo "ERROR: $*" >&2; exit 1; }

[[ $NAME =~ ^[A-Za-z0-9_.][A-Za-z0-9_.-]*$ ]] || die 'The name of the client may only have letters, digits and . _ -'

# openvpn-ui could not read files that root creates, and can change files that easyrsa runs
GROUP=$(stat -c %g "$INDEX")
[ "$(id -u)" != 0 ] || [ "$GROUP" = 0 ] ||
    die "The PKI belongs to openvpn-ui. Use its web interface, or run: docker exec -u $GROUP:$GROUP openvpn bash $0 ..."

need_ca() {
    [ -r "$EASYRSA_PKI/private/ca.key" ] ||
        die 'pki/private/ca.key is missing or not readable. If a signer keeps the CA key, use the web interface of openvpn-ui.'
}

# Prints status and serial of all certificates of the client that have not been removed
records() {
    CN="/CN=$NAME/" awk -F '\t' 'index($6 "/", ENVIRON["CN"]) && $6 !~ /\/removed=1$/ { print $1, $4 }' "$INDEX"
}

serial_of() { openssl x509 -in "$1" -noout -serial | cut -d = -f 2; }

# Adds details to a record, in the format of openvpn-ui
annotate() { # serial, text
    local text
    text=$(sed 's/[&|\\]/\\&/g' <<< "$2")
    sed -i "/\t$1\t/ s|\$|$text|" "$INDEX"
}

#!/bin/bash
# Shared by genclient.sh, revoke.sh and rmcert.sh: certificates of a client
. "$(dirname "$0")/common.sh"
export EASYRSA_BATCH=1
EASYRSA=/usr/share/easy-rsa/easyrsa
CRL=$EASYRSA_PKI/crl.pem
NAME=$1
PROFILE=$OPENVPN_DIR/clients/$NAME.ovpn

[[ $NAME =~ ^[A-Za-z0-9_.][A-Za-z0-9_.-]*$ ]] || die 'The name of the client may only have letters, digits and . _ -'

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

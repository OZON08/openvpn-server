#!/bin/bash
# Shared by pki.sh and oath-sec-gen.sh: works on the mounted folders of the server
set -e
OPENVPN_DIR=/etc/openvpn
export EASYRSA_PKI=$OPENVPN_DIR/pki
INDEX=$EASYRSA_PKI/index.txt
OATH_SECRETS=$OPENVPN_DIR/clients/oath.secrets

die() { echo "ERROR: $*" >&2; exit 1; }

# openvpn-ui could not read files that root creates, and can change files that easyrsa runs
GROUP=$(stat -c %g "$INDEX")
[ "$(id -u)" != 0 ] || [ "$GROUP" = 0 ] ||
    die "The PKI belongs to openvpn-ui. Use its web interface, or run: docker exec -u $GROUP:$GROUP openvpn bash $0 ..."

# oath.sh uses the first secret of a name, so a second one would never work
need_free_tfa_name() { # 2FA name
    [[ $1 =~ ^[A-Za-z0-9@_][A-Za-z0-9@._-]*$ ]] || die 'The 2FA name may only have letters, digits and @ . _ -'
    [ ! -f "$OATH_SECRETS" ] || ! cut -d : -f 1 "$OATH_SECRETS" | grep -qixF -e "$1" || die "The 2FA name $1 is already in use"
}

add_second_factor() { # 2FA name, name of the picture
    local secret base32 url picture=$OPENVPN_DIR/clients/$2.png
    secret=$(openssl rand -hex 15)
    base32=$(oathtool --totp -v "$secret" | sed -n 's/^Base32 secret: //p')
    url="otpauth://totp/${TFA_ISSUER:-MFA%20OpenVPN}:$1?secret=$base32"
    install -m 600 /dev/null "$picture"
    qrencode -o "$picture" "$url"
    echo "$1:$secret" >> "$OATH_SECRETS"
    echo "Scan clients/$2.png with the authenticator app, or enter this there: $url"
    echo "The picture holds the secret. Delete it afterwards."
}

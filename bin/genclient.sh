#!/bin/bash
# Creates a certificate and a profile: genclient.sh NAME [ADDRESS] [PASSWORD]
# TFA_NAME and TFA_ISSUER in the environment add a second factor.
. "$(dirname "$0")/pki.sh"
ADDRESS=${2:-dynamic.pool}
TFA_NAME=${TFA_NAME:-none}
CERT=$EASYRSA_PKI/issued/$NAME.crt
KEY=$EASYRSA_PKI/private/$NAME.key

[[ $ADDRESS =~ ^(dynamic\.pool|[0-9]+(\.[0-9]+){3})$ ]] || die "$ADDRESS is not an IPv4 address"
[[ $TFA_NAME =~ ^[A-Za-z0-9@._-]+$ ]] || die 'TFA_NAME may only have letters, digits and @ . _ -'
[ -z "$(records)" ] && [ ! -e "$KEY" ] && [ ! -e "$PROFILE" ] || die "$NAME already exists. To use the name again, revoke and remove it first."
need_ca

OPTIONS=(nopass)
if [ -n "$3" ]; then
    OPTIONS=()
    export EASYRSA_PASSOUT=env:CERT_PASSWORD CERT_PASSWORD=$3
fi
"$EASYRSA" --req-cn="$NAME" gen-req "$NAME" "${OPTIONS[@]}"
if ! "$EASYRSA" sign-req client "$NAME"; then
    rm -f "$KEY" "$EASYRSA_PKI/reqs/$NAME.req"
    die "The certificate of $NAME could not be signed"
fi
annotate "$(serial_of "$CERT")" "/name=$NAME/LocalIP=$ADDRESS/2FAName=$TFA_NAME"

# The profile uses the TLS mode of the server and holds the private key
TAG=tls-crypt DIRECTION=
if grep -qE '^[[:space:]]*tls-auth[[:space:]]' "$OPENVPN_DIR/server.conf"; then
    TAG=tls-auth DIRECTION='key-direction 1'
fi
install -m 600 /dev/null "$PROFILE"
cat > "$PROFILE" <<PROFILE
$(cat "$OPENVPN_DIR/config/client.conf")
<ca>
$(cat "$EASYRSA_PKI/ca.crt")
</ca>
<cert>
$(openssl x509 -in "$CERT")
</cert>
<key>
$(cat "$KEY")
</key>
$DIRECTION
<$TAG>
$(cat "$EASYRSA_PKI/ta.key")
</$TAG>
PROFILE

if [ "$TFA_NAME" != none ]; then
    SECRET=$(openssl rand -hex 15)
    echo "$TFA_NAME:$SECRET" >> "$OATH_SECRETS"
    BASE32=$(oathtool --totp -v "$SECRET" | sed -n 's/^Base32 secret: //p')
    echo "Enter this in the authenticator app: otpauth://totp/${TFA_ISSUER:-MFA%20OpenVPN}:$TFA_NAME?secret=$BASE32"
fi
[ "$ADDRESS" = dynamic.pool ] || echo "To give $NAME the address $ADDRESS, also create the file staticclients/$NAME, see the README."
echo "Created clients/$NAME.ovpn"

#!/bin/bash
#VERSION 0.2.3 by @d3vilh@github.com aka Mr. Philipp
set -e

#Variables
EASY_RSA=/usr/share/easy-rsa
OPENVPN_DIR=/etc/openvpn
echo "EasyRSA path: $EASY_RSA OVPN path: $OPENVPN_DIR"

# Checks a copy of a file that openvpn-ui can write. Stops the container if it is refused.
check() { # script, file
    if [ "${OPENVPN_SKIP_CONFIG_CHECK:-false}" = true ]; then
        echo "WARNING: $2 is not checked, openvpn-ui can run commands as root in this container."
    elif ! "/opt/app/bin/$1" "$2"; then
        echo 'ERROR: OpenVPN was not started. Correct the file, see "Custom scripts" in the README.' >&2
        exit 1
    fi
}

if [[ ! -f $OPENVPN_DIR/pki/ca.crt ]]; then
    export EASYRSA_BATCH=1 # see https://superuser.com/questions/1331293/easy-rsa-v3-execute-build-ca-and-gen-req-silently
    cd $EASY_RSA

    # Checked before easyrsa runs, which also loads vars left over from an earlier start.
    # Strips CRLF if the file was edited on Windows.
    rm -f "$EASY_RSA/pki/vars"
    VARS=$(mktemp)
    sed 's/\r$//' "$OPENVPN_DIR/config/easy-rsa.vars" > "$VARS"
    check check-vars.sh "$VARS"

    # Building the CA
    echo 'Setting up public key infrastructure...'
    $EASY_RSA/easyrsa init-pki

    # Copy easy-rsa variables
    mv "$VARS" "$EASY_RSA/pki/vars"

    # Listing env parameters:
    echo "Following EASYRSA variables will be used:"
    cat $EASY_RSA/pki/vars | awk '{$1=""; print $0}';

    echo 'Generating certificate authority...'
    $EASY_RSA/easyrsa build-ca nopass

    # Creating the Server Certificate, Key, and Encryption Files
    echo 'Creating the Server Certificate...'
    $EASY_RSA/easyrsa gen-req server nopass

    echo 'Sign request...'
    $EASY_RSA/easyrsa sign-req server server

    echo 'Generate Diffie-Hellman key...'
    $EASY_RSA/easyrsa gen-dh

    echo 'Generate HMAC signature...'
    openvpn --genkey tls-auth $EASY_RSA/pki/ta.key

    echo 'Create certificate revocation list (CRL)...'
    $EASY_RSA/easyrsa gen-crl
    chmod +r $EASY_RSA/pki/crl.pem

    # Copy to mounted volume
    cp -r $EASY_RSA/pki/. $OPENVPN_DIR/pki
else

    echo 'PKI already set up.'
fi

# Listing env parameters:
echo "Following EASYRSA variables were set during CA init:"
cat $OPENVPN_DIR/pki/vars | awk '{$1=""; print $0}';

# Configure network
mkdir -p /dev/net
if [ ! -c /dev/net/tun ]; then
    mknod /dev/net/tun c 10 200
fi

echo 'Configuring networking rules...'
if ! grep -q 'net.ipv4.ip_forward=1' /etc/sysctl.conf; then
  echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf; 
  echo 'IP forwarding configuration now applied:'
else
  echo 'IP forwarding configuration already applied:'
fi
sysctl -p /etc/sysctl.conf

# Management socket: its mode is 0777, so only this directory restricts access.
# The group is shared with the openvpn-ui web process, which is not root.
MI_DIR=$OPENVPN_DIR/run
mkdir -p "$MI_DIR"
chown 0:"${OPENVPN_MI_GID:-61194}" "$MI_DIR" # the host directory can belong to any user
chmod 750 "$MI_DIR"

echo 'Configuring iptables...'
echo 'NAT for OpenVPN clients'
iptables -t nat -A POSTROUTING -s $TRUST_SUB -o eth0 -j MASQUERADE
iptables -t nat -A POSTROUTING -s $GUEST_SUB -o eth0 -j MASQUERADE

echo 'Blocking ICMP for external clients'
iptables -A FORWARD -p icmp -m icmp --icmp-type echo-request -s $GUEST_SUB -j DROP
iptables -A FORWARD -p icmp -m icmp --icmp-type echo-reply -s $GUEST_SUB -j DROP

echo 'Blocking internal home subnet to access from external openvpn clients (Internet still available)'
iptables -A FORWARD -s $GUEST_SUB -d $HOME_SUB -j DROP

# Before the own rules: there, "iptables -I" can make an exception, and "-A" can restrict further
if ! /opt/app/bin/access.sh start; then
    echo 'ERROR: OpenVPN was not started, because the access rights per IP range could not be applied. Correct or remove config/access.conf.' >&2
    exit 1
fi

if [[ ! -s fw-rules.sh ]]; then
    echo "No additional firewall rules to apply."
else
    echo "Applying firewall rules"
    ./fw-rules.sh
    echo 'Additional firewall rules applied.'
fi

echo 'IPT MASQ Chains:'
iptables -t nat -L | grep MASQ
echo 'IPT FWD Chains:'
iptables -v -x -n -L | grep DROP 

rm -f "$MI_DIR/mi.sock" # a stale socket would pass the healthcheck without a listener
rm -f "$MI_DIR/version" # could be a link from the time before this directory belonged to root
install -m 644 /opt/app/version "$MI_DIR/version" # openvpn-ui shows it on the start page
# Move existing configs off the old TCP port, once the directory is shared with the UI
MI_LEGACY='^management[[:space:]]+[^[:space:]]+[[:space:]]+2080([[:space:]].*)?$'
if grep -q " $MI_DIR " /proc/mounts && grep -qE "$MI_LEGACY" "$OPENVPN_DIR/server.conf"; then
    MI_TMP=$(mktemp)
    sed -E "s|$MI_LEGACY|management $MI_DIR/mi.sock unix|" "$OPENVPN_DIR/server.conf" > "$MI_TMP"
    cat "$MI_TMP" > "$OPENVPN_DIR/server.conf" # in place, server.conf can be a single-file mount
    rm -f "$MI_TMP"
    echo 'Management interface moved to Unix socket.'
fi
grep -qE "^[[:space:]]*management[[:space:]]+$MI_DIR/mi.sock[[:space:]]+unix" "$OPENVPN_DIR/server.conf" ||
    echo "WARNING: server.conf does not use $MI_DIR/mi.sock. The healthcheck and openvpn-ui need this socket."

# OpenVPN keeps the mode of existing files and would create these as root-only
mkdir -p /var/log/openvpn
for MI_LOG in openvpn.log openvpn-status.log; do
    touch "/var/log/openvpn/$MI_LOG"
    chgrp "${OPENVPN_MI_GID:-61194}" "/var/log/openvpn/$MI_LOG"
    chmod 640 "/var/log/openvpn/$MI_LOG"
done

# OpenVPN runs as nobody and reads these on every connection. Without access it keeps
# accepting revoked certificates and ignores static client addresses, with only a log warning.
chmod o+x "$OPENVPN_DIR/pki"
[ ! -f "$OPENVPN_DIR/pki/crl.pem" ] || chmod o+r "$OPENVPN_DIR/pki/crl.pem"
[ ! -d "$OPENVPN_DIR/staticclients" ] || chmod -R o+rX "$OPENVPN_DIR/staticclients"

# Files for OpenVPN that openvpn-ui cannot change
STATE_DIR=/opt/app/state
mkdir -p "$STATE_DIR"

# Pairs of certificate and 2FA name for bin/oath.sh, which runs as nobody and cannot read index.txt
: > "$STATE_DIR/2fa-names"
[ ! -f "$OPENVPN_DIR/pki/index.txt" ] || awk -F '\t' '$1 == "V" && match($6, /\/CN=[^\/]+/) {
    cert = substr($6, RSTART + 4, RLENGTH - 4)
    if (match($6, /\/2FAName=[^\/]+/) && (name = substr($6, RSTART + 9, RLENGTH - 9)) != "none")
        print cert "\t" name
}' "$OPENVPN_DIR/pki/index.txt" > "$STATE_DIR/2fa-names"

# OpenVPN starts from a checked copy, so later changes and SIGHUP cannot bypass the check
install -m 600 "$OPENVPN_DIR/server.conf" "$STATE_DIR/server.conf"
# The address pool is in pki by default, where openvpn-ui could replace it by a link. The
# copy uses the run directory instead and takes over existing addresses once.
POOL='^([[:space:]]*ifconfig-pool-persist[[:space:]]+)(/etc/openvpn/)?pki/ipp\.txt([[:space:]]|$)'
if grep -qE "$POOL" "$STATE_DIR/server.conf"; then
    sed -i -E "s#$POOL#\1$MI_DIR/ipp.txt\3#" "$STATE_DIR/server.conf"
    [ -e "$MI_DIR/ipp.txt" ] || cp -P "$OPENVPN_DIR/pki/ipp.txt" "$MI_DIR/ipp.txt" 2>/dev/null || true
    [ ! -L "$MI_DIR/ipp.txt" ] || rm "$MI_DIR/ipp.txt"
fi
check check-config.sh "$STATE_DIR/server.conf"

# Applies changed access rights while OpenVPN runs
/opt/app/bin/access.sh watch &

echo 'Start openvpn process...'
exec /usr/sbin/openvpn --cd $OPENVPN_DIR --script-security 2 --config $STATE_DIR/server.conf

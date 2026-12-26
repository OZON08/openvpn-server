#!/bin/sh
# Usage: check-vars.sh FILE
# EasyRSA runs its vars file as a shell script, as root when the PKI is created, and
# openvpn-ui can write that file. Only plain set_var lines are accepted. Paths are
# refused, because EASYRSA_OPENSSL and others would point to a program or its config.
# A comment needs a blank before it, otherwise the shell reads # as part of the word.
tr -d '\0' < "$1" | cmp -s - "$1" || { echo "ERROR: easy-rsa.vars contains null bytes" >&2; exit 1; }
LC_ALL=C awk '
/^[ \t]*(#.*)?$/ { next }
!/^[ \t]*set_var[ \t]+EASYRSA_[A-Z0-9_]+[ \t]+("[^"$`\\\/]*"|[A-Za-z0-9._-]+)([ \t]+#.*|[ \t]*)$/ {
    print "ERROR: easy-rsa.vars line " NR ": only set_var EASYRSA_NAME \"value\" is allowed, without $ ` \\ or /" > "/dev/stderr"
    failed = 1
}
END { exit failed }' "$1"

#!/bin/bash
# Usage: check-config.sh FILE
# Refuses a server.conf that runs or overwrites files outside the allowed places.
# openvpn-ui can write server.conf, and OpenVPN starts as root.
CONF=$1
OPENVPN_DIR=/etc/openvpn
FAILED=0

# Settings of OpenVPN 2.7 for a server that cannot run, load or write a file. Everything
# else is refused, so new or unknown settings are not allowed by accident.
HARMLESS='
allow-compression allow-recursive-routing askpass auth auth-gen-token auth-gen-token-secret auth-nocache
auth-user-pass-optional bcast-buffers bind bind-dev block-ipv6 block-outside-dns ca capath ccd-exclusive cert cipher
client-cert-not-required client-config-dir client-nat client-to-client comp-lzo comp-noadapt compat-mode compat-names
compress connect-freq connect-freq-initial connect-retry connect-retry-max connect-timeout crl-verify daemon
data-ciphers data-ciphers-fallback dev dev-node dev-type dh dhcp-option disable-dco disable-occ down-pre duplicate-cn
ecdh-curve echo errors-to-stderr explicit-exit-notify extra-certs fast-io float force-tls-key-material-export fragment
group hand-window hash-size ifconfig ifconfig-ipv6 ifconfig-ipv6-pool ifconfig-noexec ifconfig-nowarn ifconfig-pool
ifconfig-push-constraint ignore-unknown-option inactive keepalive key key-derivation key-direction
keying-material-exporter link-mtu lladdr local lport machine-readable-output management-client-auth
management-client-group management-client-user management-forget-disconnect management-hold management-log-cache
management-signal mark max-clients max-packet-size max-routes max-routes-per-client mlock mode mssfix mtu-disc
mtu-dynamic mtu-test multihome mute mute-replay-warnings ncp-ciphers nice no-name-remapping no-replay nobind
ns-cert-type opt-verify passtos peer-fingerprint persist-key persist-local-ip persist-remote-ip persist-tun ping
ping-exit ping-restart ping-timer-rem pkcs12 port prng proto proto-force protocol-flags push push-peer-info
push-remove push-reset rcvbuf remap-usr1 remote-cert-eku remote-cert-ku remote-cert-tls reneg-bytes reneg-pkts
reneg-sec replay-window resolv-retry route route-delay route-gateway route-ipv6 route-ipv6-gateway route-metric
route-noexec route-table rport script-security server server-bridge server-ipv6 session-timeout shaper sndbuf
socket-flags stale-routes-check status-version suppress-timestamps syslog tcp-nodelay tcp-queue-limit tls-auth
tls-cert-profile tls-cipher tls-ciphersuites tls-crypt tls-crypt-v2 tls-crypt-v2-max-age tls-exit tls-groups
tls-server tls-timeout tls-version-max tls-version-min topology tran-window tun-ipv6 tun-mtu tun-mtu-extra tun-mtu-max
txqueuelen udp-mtu up-delay up-restart use-prediction-resistance user username-as-common-name verb verify-client-cert
verify-hash verify-x509-name vlan-accept vlan-pvid vlan-tagging x509-track x509-username-field'
# These run a script
HOOKS='
up down ipchange route-up route-pre-down client-connect client-disconnect client-crresponse learn-address
auth-user-pass-verify tls-verify tls-crypt-v2-verify dns-updown'
# These write a file, or replace one by a socket
WRITES='
log log-append status writepid ifconfig-pool-persist replay-persist management tmp-dir tls-export-cert'
# Settings whose content can be part of server.conf, such as <ca>
INLINE='
auth-gen-token-secret ca cert crl-verify dh extra-certs key peer-fingerprint pkcs12 tls-auth tls-crypt tls-crypt-v2
verify-hash'
export HARMLESS HOOKS WRITES INLINE

refuse() { # line number, reason
    echo "ERROR: server.conf line $1: $2" >&2
    FAILED=1
}

# Prints "refuse LINE REASON" or "write LINE PATH"
parse() {
    LC_ALL=C awk '
    function plain(s) { gsub(/["\047\\]/, "", s); return s }
    # First argument of s
    function argument(s,    quote, end) {
        quote = substr(s, 1, 1)
        if (quote == "\"" || quote == "\047") {
            s = substr(s, 2)
            end = index(s, quote)
            return substr(s, 1, end - 1)
        }
        sub(/[ \t].*/, "", s)
        return s
    }
    function shift() { sub(/^[^ \t]+[ \t]*/, "", rest) }
    function first(    word) { word = rest; sub(/[ \t].*/, "", word); word = plain(word); sub(/^--/, "", word); return word }
    function fill(set, variable,    list, i) { split(ENVIRON[variable], list); for (i in list) set[list[i]] }
    function refuse(reason) { print "refuse", NR, reason }
    BEGIN {
        fill(harmless, "HARMLESS"); fill(hook, "HOOKS"); fill(writes, "WRITES"); fill(inline, "INLINE")
    }
    NR == 1 { sub(/^\357\273\277/, "") }
    # OpenVPN continues reading after 255 characters as if a new line started. Spaces count too.
    length($0) > 250 { refuse("longer than 250 characters"); next }
    { gsub(/\r/, " "); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "") }
    /[\001-\010\013-\037]/ { refuse("contains control characters"); next }
    # Same rule as in OpenVPN: the block ends at the first line that starts with the closing tag
    closing {
        if ($0 == closing) closing = ""
        else if (/^</) refuse("only " closing " may start with < in this block")
        next
    }
    /^<[a-z0-9-]+>$/ && (substr($0, 2, length($0) - 2) in inline) { closing = "</" substr($0, 2); next }
    /^([#;]|$)/ { next }
    # OpenVPN splits "up"/x into two words and knows escapes. Quotes are only accepted
    # around a whole argument, so that this script and OpenVPN see the same words.
    /["\047\\]/ && !/^[A-Za-z0-9-]+([ \t]+("[^"\\]*"|\047[^\047\\]*\047|[^"\047\\ \t]+))*([ \t]+[#;].*)?$/ {
        refuse("quotes are only allowed around a whole argument, and backslashes not at all")
        next
    }
    {
        rest = $0
        while (first() == "setenv") {
            shift()
            if (first() != "opt") {
                # Variables reach the scripts, PATH for example would replace their commands
                if (first() !~ /^(FORWARD_COMPATIBLE|UV_.*)$/)
                    refuse("setenv only allows FORWARD_COMPATIBLE and UV_*, set others in the Compose file")
                next
            }
            shift()
        }
        name = first(); shift()
        value = argument(rest)
        if (name in harmless || name == "cd" && value == "/etc/openvpn") next
        if (name == "port-share" && rest ~ /^[^ \t"\047]+[ \t]+[0-9]+([ \t]+[#;].*)?$/) next # third argument is a directory
        if (name in hook) {
            if (name == "dns-updown" && value ~ /^(force|disable)$/) next
            sub(/[ \t].*/, "", value)
            # openvpn-ui owns server.conf, which could start with a shebang. The other
            # bundled scripts write to paths that openvpn-ui could replace by links.
            if (value !~ /^(\/opt\/app\/bin\/(client-disconnect|oath)\.sh|\/(opt\/app|etc\/openvpn)\/[A-Za-z0-9._-]+)$/ ||
                value ~ /^(\/etc\/openvpn\/server\.conf|\/opt\/app\/(docker-entrypoint|fw-rules)\.sh)$/)
                refuse("\"" name "\" may only run bin/client-disconnect.sh, bin/oath.sh or a script directly in /opt/app/ or /etc/openvpn/")
        } else if (name in writes && rest != "") {
            if (name == "management" && rest ~ /^[^ \t"\047]+[ \t]+[0-9]+([ \t]|$)/) next # TCP address
            if (name ~ /^(tmp-dir|tls-export-cert)$/) value = value "/file"
            if (value ~ /^[A-Za-z0-9._\/-]+$/) print "write", NR, value
            else refuse("\"" name "\" has an unsupported path")
        } else refuse("\"" name "\" is not an allowed setting")
    }
    END { if (closing) refuse(closing " is missing") }' "$CONF"
}

tr -d '\0' < "$CONF" | cmp -s - "$CONF" || refuse 0 "file contains null bytes"

RESULT=$(parse) || refuse 0 "file could not be checked"
while read -r kind line value; do
    case $kind in
        refuse) refuse "$line" "$value" ;;
        write)
            case $value in
                /dev/null | /dev/stdout | /dev/stderr) continue ;;
                /*) ;;
                *) value=$OPENVPN_DIR/$value ;;
            esac
            # openvpn-ui could place links in its directories, also after this check
            case $(readlink -f "$value") in
                "$OPENVPN_DIR"/config/* | "$OPENVPN_DIR"/clients/* | "$OPENVPN_DIR"/staticclients/* | "$OPENVPN_DIR"/pki/*)
                    refuse "$line" "$value is in a directory that openvpn-ui can write" ;;
                /var/log/openvpn/* | "$OPENVPN_DIR"/*/* | /run/* | /tmp/*) ;;
                *) refuse "$line" "$value must be in an existing directory: /var/log/openvpn, /run, /tmp or below $OPENVPN_DIR" ;;
            esac ;;
    esac
done <<< "$RESULT"

exit "$FAILED"

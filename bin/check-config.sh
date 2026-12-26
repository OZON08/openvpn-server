#!/bin/bash
# Usage: check-config.sh FILE
# Refuses a server.conf that runs or overwrites files outside the allowed places.
# openvpn-ui can write server.conf, and OpenVPN starts as root.
CONF=$1
OPENVPN_DIR=/etc/openvpn
FAILED=0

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
    function refuse(reason) { print "refuse", NR, reason }
    BEGIN {
        split("up down ipchange route-up route-pre-down client-connect client-disconnect client-crresponse " \
              "learn-address auth-user-pass-verify tls-verify tls-crypt-v2-verify dns-updown", list, " ")
        for (i in list) hook[list[i]]
        split("config plugin engine providers pkcs11-providers chroot cd iproute genkey setenv-safe", list2, " ")
        for (i in list2) forbidden[list2[i]]
        split("log log-append status writepid ifconfig-pool-persist replay-persist management tmp-dir tls-export-cert", list3, " ")
        for (i in list3) writes[list3[i]]
    }
    NR == 1 { sub(/^\357\273\277/, "") }
    { gsub(/\r/, " "); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "") }
    # OpenVPN continues reading after 255 characters as if a new line started
    length($0) > 250 { refuse("longer than 250 characters"); next }
    /[\001-\010\013-\037]/ { refuse("contains control characters"); next }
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
        if (name in forbidden) {
            if (name != "cd" || value != "/etc/openvpn") refuse("\"" name "\" is not allowed")
        } else if (name in hook) {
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
        }
    }' "$CONF"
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

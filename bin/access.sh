#!/bin/bash
# Usage: access.sh start|watch
# Builds firewall rules from the access rights per IP range in config/access.conf. openvpn-ui can
# write that file, so only addresses and two words are accepted, and the rules only restrict.
DIR=/etc/openvpn
WANTED=$DIR/config/access.conf
RUN=$DIR/run # openvpn-ui can only read here
NEW=$RUN/access.new
ACTIVE=$RUN/access.conf
STATE=$RUN/access.state
MAX_BYTES=65536
PRIVATE=10.0.0.0/8,172.16.0.0/12,192.168.0.0/16,100.64.0.0/10,169.254.0.0/16
ERROR=
umask 077

checksum() { sha256sum "$1" | cut -d ' ' -f 1; }

# Copies the wanted file to $NEW, so that nobody can change it after the check.
# FOUND is its checksum, "none" or "unusable".
look() {
    rm -f "$NEW"
    FOUND=none
    [ -e "$WANTED" ] || [ -L "$WANTED" ] || return 0
    FOUND=unusable
    [ -f "$WANTED" ] && [ ! -L "$WANTED" ] || return 0
    timeout 2 head -c $((MAX_BYTES + 1)) "$WANTED" > "$NEW" || return 0
    [ "$(stat -c %s "$NEW")" -le "$MAX_BYTES" ] && tr -d '\0' < "$NEW" | cmp -s - "$NEW" || return 0
    FOUND=$(checksum "$NEW")
}

# Prints "BLOCK RIGHT" for each part of a range that one rule can match, or the number of the first wrong line
blocks() { # file
    LC_ALL=C awk '
    function number(address,    part, i) {
        if (split(address, part, ".") != 4) return -1
        for (i = 1; i <= 4; i++) if (part[i] !~ /^(0|[1-9][0-9]?[0-9]?)$/ || part[i] > 255) return -1
        return ((part[1] * 256 + part[2]) * 256 + part[3]) * 256 + part[4]
    }
    function address(n) {
        return int(n / 16777216) "." int(n / 65536) % 256 "." int(n / 256) % 256 "." n % 256
    }
    { sub(/\r$/, ""); wrong = NR > 500 }
    !wrong && /^(#.*)?$/ { next }
    !wrong && !/^[0-9.]+ [0-9.]+ (home|internet)$/ { wrong = 1 }
    !wrong { first = number($1); last = number($2); wrong = first < 0 || last < first }
    wrong { print NR; failed = 1; exit }
    {
        while (first <= last) {
            size = 1
            for (bits = 32; bits > 0 && first % (size * 2) == 0 && first + size * 2 - 1 <= last; bits--) size *= 2
            print address(first) "/" bits, $3
            first += size
        }
    }
    END { exit failed }' "$1"
}

# Allowed traffic returns to the other rules, which can still block it
rules() { # blocks
    local answers='-m conntrack --ctstate ESTABLISHED,RELATED --ctdir REPLY -j RETURN' block right
    printf '%s\n' '*filter' ':RIGHTS_FWD - [0:0]' ':RIGHTS_IN - [0:0]' "-A RIGHTS_FWD $answers" "-A RIGHTS_IN $answers"
    while read -r block right; do
        [ -n "$block" ] || continue
        echo "-A RIGHTS_FWD -s $block -o tun+ -j DROP" # other clients
        if [ "$right" = home ]; then
            echo "-A RIGHTS_FWD -s $block -d $HOME_SUB -j RETURN"
            echo "-A RIGHTS_FWD -s $block -j DROP"
        else
            echo "-A RIGHTS_FWD -s $block -d $HOME_SUB,$PRIVATE -j DROP"
            echo "-A RIGHTS_IN -s $block -p udp --dport 53 -j RETURN"
            echo "-A RIGHTS_IN -s $block -p tcp --dport 53 -j RETURN"
            echo "-A RIGHTS_IN -s $block -j DROP"
        fi
    done <<< "$1"
    echo COMMIT
}

# Replaces all rules in one step. After an error the old ones stay.
load() { # file
    local parsed
    ERROR=
    if ! parsed=$(blocks "$1"); then
        ERROR="line ${parsed##*$'\n'}"
    elif ! rules "$parsed" | iptables-restore --noflush; then
        ERROR=firewall
    fi
    [ -z "$ERROR" ]
}

# Applies the file that look found
take() {
    case $FOUND in
        none) ERROR= ;; # the last rights stay
        unusable) ERROR=file ;;
        *) load "$NEW" && mv "$NEW" "$ACTIVE" ;;
    esac
}

# Tells openvpn-ui what applies
confirm() {
    local file=- count=0 state
    [ ! -f "$ACTIVE" ] || { file=$(checksum "$ACTIVE"); count=$(grep -c '^[0-9]' "$ACTIVE"); }
    state=$(printf '%s\n' "version $(cat /opt/app/version)" "trust $TRUST_SUB" "guest $GUEST_SUB" "home $HOME_SUB" \
        "file $file" ${ERROR:+"error $ERROR"})
    [ "$state" != "$(cat "$STATE" 2> /dev/null)" ] || return 0
    printf '%s\n' "$state" > "$STATE.new" && chmod 644 "$STATE.new" && mv "$STATE.new" "$STATE"
    if [ -n "$ERROR" ]; then
        [ "$file" = - ] && state='No rights per range apply.' || state='The last ones still apply.'
        echo "WARNING: access rights per IP range: error in config/access.conf ($ERROR). $state" >&2
    else
        echo "Access rights per IP range: $count restricted."
    fi
}

# Fails if the wanted rights cannot be applied and no earlier ones can replace them
start() {
    local chain problem failed=0
    rm -f "$STATE" "$STATE.new"
    [ ! -L "$ACTIVE" ] || rm "$ACTIVE"
    for chain in FORWARD:RIGHTS_FWD INPUT:RIGHTS_IN; do
        iptables -N "${chain#*:}" 2> /dev/null || iptables -F "${chain#*:}" || return 1
        iptables -C "${chain%:*}" -j "${chain#*:}" 2> /dev/null || iptables -I "${chain%:*}" -j "${chain#*:}" || return 1
    done
    look
    take
    if [ "$FOUND" = none ] || [ -n "$ERROR" ]; then
        problem=$ERROR
        if [ -f "$ACTIVE" ]; then load "$ACTIVE"; else [ -z "$problem" ]; fi || failed=1
        ERROR=${ERROR:-$problem}
    fi
    confirm
    return "$failed"
}

watch() {
    local seen=
    while sleep 2; do
        look
        [ "$FOUND" != "$seen" ] || continue
        take
        [ "$ERROR" = firewall ] || seen=$FOUND # tried again otherwise
        confirm
    done
}

case $1 in
    start | watch) "$1" ;;
    *) sed -n 2p "$0" >&2; exit 2 ;;
esac

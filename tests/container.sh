#!/bin/bash
# Unit tests for bin/access.sh, bin/check-config.sh, bin/check-vars.sh and bin/oath.sh, started by run.sh
FAILED=0
CONF=/tmp/server.conf
STATE=/opt/app/state
SECRET=0123456789abcdef0123456789abcd
OTHER=fedcba9876543210fedcba98765432

report() { # name, expected, actual
    [ "$2" = "$3" ] && echo "ok    $1" || { echo "FAIL  $1 (expected $2, got $3)"; FAILED=1; }
}
check() { # script, accept|refuse, name, file text in printf format
    printf -- "$4\n" > "$CONF"
    "/opt/app/bin/$1" "$CONF" > /dev/null 2>&1
    case $? in 0) got=accept ;; 1) got=refuse ;; *) got=error ;; esac
    report "$1: $3" "$2" "$got"
}
config() { check check-config.sh "$@"; }
vars() { check check-vars.sh "$@"; }
login() { # accept|refuse, name, certificate, user, code
    printf '%s\n%s\n' "$4" "$5" > /tmp/pass
    common_name=$3 sh /opt/app/bin/oath.sh /tmp/pass > /dev/null 2>&1 && got=accept || got=refuse
    report "2fa: $2" "$1" "$got"
}

mkdir -p /etc/openvpn/{pki,config,clients,run} /var/log/openvpn "$STATE"
ln -s /opt/app/bin/oath.sh /etc/openvpn/pki/link
LONG=$(printf 'x%.0s' {1..260})

config accept "own up script"           'up /etc/openvpn/up-script.sh'
config accept "own up script, quoted"   'up "/etc/openvpn/up-script.sh arg"'
config accept "bundled hook"            'client-disconnect /opt/app/bin/client-disconnect.sh'
config accept "2FA lines of the UI"     'script-security 2\nauth-user-pass-verify /opt/app/bin/oath.sh via-file'
config accept "comments and CRLF"       '# up /tmp/x\r\n;plugin x\r\nport 1194\r'
config accept "inline key"              '<ca>\n-----BEGIN CERTIFICATE-----\nMIIB+a/b=\n-----END CERTIFICATE-----\n</ca>'
config accept "usual files"             'log /var/log/openvpn/openvpn.log\nstatus /var/log/openvpn/s.log 10\nifconfig-pool-persist run/ipp.txt'
config accept "harmless variables"      'setenv FORWARD_COMPATIBLE 1\nsetenv opt block-outside-dns'
config accept "default DNS script"      'dns-updown disable'
for hook in up down ipchange route-up route-pre-down client-connect client-disconnect client-crresponse \
            learn-address auth-user-pass-verify tls-verify tls-crypt-v2-verify dns-updown; do
    config refuse "$hook in a UI directory" "$hook /etc/openvpn/config/x.sh"
done
config refuse "shell as command"        'up "/bin/sh /etc/openvpn/config/x.sh"'
config refuse "parent directory"        'up /opt/app/../../etc/openvpn/config/x.sh'
config refuse "server.conf as script"   'up /etc/openvpn/server.conf'
config refuse "other bundled script"    'up "/opt/app/bin/oath-sec-gen.sh x"'
config accept "mounted script"          'auth-user-pass-verify /opt/app/checkpsw.sh via-env'
config refuse "quoted directive"        '"up" /etc/openvpn/config/x.sh'
config refuse "escaped directive"       'u\\p /etc/openvpn/config/x.sh'
config refuse "directive with dashes"   '  --up /etc/openvpn/config/x.sh'
config refuse "byte order mark"         '\357\273\277up /etc/openvpn/config/x.sh'
config refuse "setenv opt"              'setenv opt up /etc/openvpn/config/x.sh'
config refuse "quote in the path"       'up "/opt/app/bin/oath.sh"/../x.sh'
config refuse "overlong line"           "$LONG up /etc/openvpn/config/x.sh"
config refuse "null byte"               'port 1194\0\nup /opt/app/x'
config refuse "PATH for scripts"        'setenv PATH /etc/openvpn/config'
config refuse "switch off the check"    'setenv OPENVPN_SKIP_CONFIG_CHECK true'
config refuse "entrypoint as hook"      'up /opt/app/docker-entrypoint.sh'
config refuse "firewall rules as hook"  'up /opt/app/fw-rules.sh'
config refuse "variables of the hook"   'setenv OPENVPN_UI_URL -K/etc/openvpn/config/x'
config refuse "setenv-safe"             'setenv-safe UI_URL -K/etc/openvpn/config/x'
config refuse "setenv with dashes"      '--setenv opt up /etc/openvpn/config/x.sh'
config refuse "no blank after quote"    '"up"/etc/openvpn/config/x.sh'
config refuse "plugin without blank"    '"plugin"/etc/openvpn/config/x.so'
config refuse "socket without blank"    'management "/opt/app/bin/oath.sh"unix'
config refuse "quote after setenv opt"  'setenv opt "up"/etc/openvpn/config/x.sh'
config refuse "quoted opt"              'setenv "opt" up /etc/openvpn/config/x.sh'
config accept "quoted push and comment" 'push "route 10.0.60.0 255.255.255.0"   # the client'"'"'s route'
config accept "single quotes"           "push 'dhcp-option DNS 1.1.1.1'"
config refuse "pool in a UI directory"  'ifconfig-pool-persist pki/ipp.txt'
config accept "two inline blocks"       '<ca>\nup /x\n plugin /x\n </ca>\n<tls-crypt>\n# 2048 bit key\n</tls-crypt>\nport 1194'
config refuse "hook after a block"      '<ca>\nMIIB\n </ca>\nup /etc/openvpn/config/x.sh'
config refuse "text after a block end"  '<ca>\nMIIB\n</ca> x'
config refuse "tag in a block"          '<ca>\n<tls-crypt>\n</ca>'
config refuse "indented block end"      "<ca>\\n$(printf '%253s' '')</ca>\\n<key>\\n</ca>\\nlog /opt/app/x\\n<key>\\n</key>"
config refuse "spaces after a setting"  "port 1194$(printf '%250s' '')"
config refuse "block without end"       '<ca>\nMIIB'
config refuse "hook as a block"         '<up>\n/etc/openvpn/config/x.sh\n</up>'
config refuse "block with a comment"    '<ca> # x\n</ca>'
config accept "port sharing"            'port-share 127.0.0.1 443'
config refuse "port sharing directory"  'port-share 127.0.0.1 443 /etc/openvpn/config'
config refuse "unknown setting"         'brand-new-option /x'
for directive in config plugin engine providers pkcs11-providers chroot cd iproute genkey management-client setcon; do
    config refuse "$directive" "$directive /etc/openvpn/config/x"
done
config refuse "log over a script"       'log /opt/app/fw-rules.sh'
config refuse "log over the up script"  'log up-script.sh'
config accept "management socket"       'management /etc/openvpn/run/mi.sock unix  # comment'
config accept "management on TCP"       'management 127.0.0.1 2080'
config refuse "socket over a script"    'management /opt/app/bin/oath.sh "un"ix'
config refuse "socket path with number" 'management "/etc/openvpn/config/x 1 /../../../../opt/app/bin/oath.sh" unix'
config refuse "temporary UI directory"  'tmp-dir /etc/openvpn/config'
config accept "temporary directory"     'tmp-dir /tmp'
config refuse "exported certificates"   'tls-export-cert /opt/app'
config refuse "log in a UI directory"   'log pki/x.log'
config refuse "pool through symlink"    'ifconfig-pool-persist pki/link'
config refuse "status through symlink"  'status pki/link'
config refuse "path with a space"       'status "pki/a /../../../../opt/app/bin/oath.sh"'

vars accept "usual lines"               '# $(id)\n\nset_var EASYRSA_DN "org"\nset_var EASYRSA_REQ_ORG "Müller & Co (IT)" # note\nset_var EASYRSA_KEY_SIZE 4096'
vars refuse "command substitution"      'set_var EASYRSA_REQ_CN "x$(id)"'
vars refuse "backticks"                 'set_var EASYRSA_REQ_CN "x`id`"'
vars refuse "second command"            'set_var EASYRSA_REQ_CN "x"; id'
vars refuse "plain command"             'id'
vars refuse "command after # in a word" 'set_var EASYRSA_DN "org"#;id'
vars refuse "command after a number"    'set_var EASYRSA_KEY_SIZE 4096#;id'
vars refuse "open quote"                'set_var EASYRSA_REQ_CN "x\nid"'
vars refuse "path to a program"         'set_var EASYRSA_OPENSSL "/etc/openvpn/config/x.sh"'
vars refuse "null byte"                 '#\0\nset_var EASYRSA_DN "org"'

printf 'alice@example.org:%s\nbob:%s\ncarol:%s\n' "$SECRET" "$OTHER" "$OTHER" > /etc/openvpn/clients/oath.secrets
printf 'alice\talice@example.org\nbob\tbob\n' > "$STATE/2fa-names"
code() { oathtool --totp "$1"; }
login accept "own name and code"         alice Alice@example.org "$(code $SECRET)"
login refuse "wrong code"                alice alice@example.org 000000
login refuse "empty code"                alice alice@example.org ''
login refuse "unknown user, empty code"  dave  dave ''
login refuse "empty user"                alice '' "$(code $SECRET)"
login refuse "pattern as name"           alice '.*' "$(code $SECRET)"
login refuse "part of a name"            dave  'example.org' "$(code $SECRET)"
login refuse "name of another cert"      alice bob "$(code $OTHER)"
login refuse "bound name, unbound cert"  dave  bob "$(code $OTHER)"
login accept "both not bound yet"        dave  carol "$(code $OTHER)"

# Access rights per IP range. The container has its own firewall and no network.
export TRUST_SUB=10.0.70.0/24 GUEST_SUB=10.0.71.0/24 HOME_SUB=192.168.88.0/24,192.168.99.0/24
RIGHTS=/etc/openvpn/config/access.conf
RUN=/etc/openvpn/run
access() { timeout 5 /opt/app/bin/access.sh start > /tmp/access.log 2>&1; }
state() { sed -n "s/^$1 //p" "$RUN/access.state" 2> /dev/null; }
sum() { sha256sum "$1" | cut -d ' ' -f 1; }
reset() { rm -rf "$RIGHTS" "$RUN"/access.*; iptables -F; }
rules() { # chain, start of the source address
    iptables -S "RIGHTS_$1" 2> /dev/null | sed -n "s/^-A RIGHTS_$1 //p" | grep -F -- "$2"
}
rights() { # accept|refuse, name, file text in printf format
    reset
    printf -- "$3" > "$RIGHTS"
    access; local status=$?
    case "$status $(state file) $(state error)" in
        "0 $(sum "$RIGHTS") ") got=accept ;;
        "1 - "?*) got=refuse ;; # OpenVPN must not start without the wanted rights
        *) got="exit $status" ;;
    esac
    report "rights: $2" "$1" "$got"
}
rights accept "one range"               '10.0.70.50 10.0.70.99 home\n'
rights accept "comments and CRLF"       '# note\r\n\r\n10.0.71.2 10.0.71.254 internet\r\n'
rights accept "single address"          '10.0.70.5 10.0.70.5 internet'
rights accept "empty file"              ''
rights accept "500 lines"               "$(printf '#\\n%.0s' {1..500})"
rights refuse "501 lines"               "$(printf '#\\n%.0s' {1..501})"
rights refuse "wrong order"             '10.0.70.99 10.0.70.50 home\n'
rights refuse "number above 255"        '10.0.70.5 10.0.70.300 home\n'
rights refuse "leading zero"            '010.0.70.5 10.0.70.6 home\n'
rights refuse "three numbers"           '10.0.70 10.0.70.6 home\n'
rights refuse "IPv6"                    'fd00::1 fd00::2 home\n'
rights refuse "unknown right"           '10.0.70.5 10.0.70.6 full\n'
rights refuse "right in capitals"       '10.0.70.5 10.0.70.6 HOME\n'
rights refuse "no right"                '10.0.70.5 10.0.70.6\n'
rights refuse "fourth word"             '10.0.70.5 10.0.70.6 home x\n'
rights refuse "command"                 '10.0.70.5 10.0.70.6 home;id\n'
rights refuse "option of iptables"      '10.0.70.5 10.0.70.6 home -j ACCEPT\n'
rights refuse "null byte"               '#\0\n10.0.70.5 10.0.70.6 home\n'
rights refuse "large file"              "#$(printf 'x%.0s' {1..65600})"
rights refuse "one wrong line"          '10.0.70.50 10.0.70.99 home\n10.0.70.5 home\n'
report "rights: number of the wrong line" "line 2" "$(state error)"
report "rights: nothing of a refused file" "" "$(rules FWD 10.0.70)"

echo 'top secret' > /etc/openvpn/pki/secret
unusual() { # name, command that creates the file
    reset; eval "$2"; access; status=$?
    report "rights: $1" "1 file" "$status $(state error)"
    grep -rqs secret /tmp/access.log "$RUN" && report "rights: $1 stays secret" no yes
}
unusual "link"      'ln -s /etc/openvpn/pki/secret "$RIGHTS"'
unusual "dead link" 'ln -s /nowhere "$RIGHTS"'
unusual "directory" 'mkdir "$RIGHTS"'
unusual "FIFO"      'mkfifo "$RIGHTS"'

apply() { reset; printf -- "$1" > "$RIGHTS"; access; }
blocks() { rules FWD '-o tun+ -j DROP' | sed 's/^-s \([^ ]*\) .*/\1/' | tr '\n' ' '; }
apply '10.0.70.50 10.0.70.99 home\n'
report "rights: blocks of a range" "10.0.70.50/31 10.0.70.52/30 10.0.70.56/29 10.0.70.64/27 10.0.70.96/30 " "$(blocks)"
REPLY_RULE='-m conntrack --ctstate RELATED,ESTABLISHED --ctdir REPLY -j RETURN'
report "rights: answers come first" "$REPLY_RULE|$REPLY_RULE" "$(rules FWD -j | head -1)|$(rules IN -j | head -1)"
report "rights: only home network" "-s 10.0.70.64/27 -o tun+ -j DROP
-s 10.0.70.64/27 -d 192.168.88.0/24 -j RETURN
-s 10.0.70.64/27 -d 192.168.99.0/24 -j RETURN
-s 10.0.70.64/27 -j DROP" "$(rules FWD 10.0.70.64/27)"
report "rights: home may use the server" "" "$(rules IN 10.0.70)"
apply '10.0.71.2 10.0.71.254 internet\n'
report "rights: number of blocks" 13 "$(blocks | wc -w)"
report "rights: only internet" "-s 10.0.71.64/26 -o tun+ -j DROP
$(printf -- '-s 10.0.71.64/26 -d %s -j DROP\n' 192.168.88.0/24 192.168.99.0/24 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 100.64.0.0/10 169.254.0.0/16)" "$(rules FWD 10.0.71.64/26)"
report "rights: only DNS on the server" "-s 10.0.71.64/26 -p udp -m udp --dport 53 -j RETURN
-s 10.0.71.64/26 -p tcp -m tcp --dport 53 -j RETURN
-s 10.0.71.64/26 -j DROP" "$(rules IN 10.0.71.64/26)"
report "rights: nothing is allowed for good" "" "$(rules FWD ACCEPT; rules IN ACCEPT)"
apply '192.168.250.126 192.168.251.1 home\n'
report "rights: high addresses" "192.168.250.126/31 192.168.250.128/25 192.168.251.0/31 " "$(blocks)"
apply '0.0.0.0 255.255.255.255 home\n'
report "rights: all addresses" "0 -o tun+ -j DROP" "$? $(rules FWD '-o tun+')"
report "rights: state" "version $(cat /opt/app/version)
trust $TRUST_SUB
guest $GUEST_SUB
home $HOME_SUB
file $(sum "$RIGHTS")" "$(cat "$RUN/access.state" 2> /dev/null)"
report "rights: modes" "644 600" "$(stat -c %a "$RUN/access.state" "$RUN/access.conf" 2> /dev/null | xargs)"

# A new start of the container: the firewall is empty, the files are left
restart() { iptables -F; iptables -X RIGHTS_FWD; iptables -X RIGHTS_IN; access; }
apply '10.0.70.50 10.0.70.99 home\n'
GOOD=$(sum "$RIGHTS"); BEFORE=$(iptables -S)
printf 'broken\n' > "$RIGHTS"; restart
report "rights: broken file at the start" "0 $GOOD line 1" "$? $(state file) $(state error)"
report "rights: last rights at the start" "$BEFORE" "$(iptables -S)"
rm "$RIGHTS"; restart
report "rights: missing file at the start" "$GOOD " "$(state file) $(state error)"
report "rights: last rights without a file" "$BEFORE" "$(iptables -S)"
printf 'broken\n' > "$RUN/access.conf"; restart
report "rights: no file and a broken copy" 1 "$?"
reset; access
report "rights: no file at all" "0 -  " "$? $(state file) $(state error) $(rules FWD -s)"

iptables -I FORWARD -s 10.9.9.1 -j ACCEPT; iptables -A FORWARD -s 10.9.9.2 -j DROP
report "rights: order with fw-rules.sh" "10.9.9.1/32 RIGHTS_FWD 10.9.9.2/32" \
    "$(iptables -S FORWARD | sed -n 's/^-A FORWARD \(-s\|-j\) \([^ ]*\).*/\2/p' | xargs)"

/opt/app/bin/access.sh watch > /tmp/watch.log 2>&1 & WATCH=$!
change() { printf -- "$1" > "$RIGHTS"; sleep 4; }
change 'broken\n'
report "rights: no promise without earlier rights" "- line 1 0" "$(state file) $(state error) $(grep -c 'still apply' /tmp/watch.log)"
change '10.0.71.2 10.0.71.3 internet\n'
report "rights: applied while running" "$(sum "$RIGHTS") 10.0.71.2/31 " "$(state file) $(blocks)"
GOOD=$(sum "$RIGHTS"); change '10.0.71.2 10.0.71.3 all\n'; sleep 2
report "rights: broken file while running" "$GOOD line 1 10.0.71.2/31 " "$(state file) $(state error) $(blocks)"
report "rights: one warning per file" 2 "$(grep -c WARNING /tmp/watch.log)"
rm "$RIGHTS"; sleep 3
report "rights: file removed while running" "$GOOD  10.0.71.2/31 " "$(state file) $(state error) $(blocks)"
change ''
report "rights: all restrictions removed" "$(sum "$RIGHTS") " "$(state file) $(blocks)"
kill "$WATCH"

before() { # name, first pattern, second pattern
    awk -v a="$2" -v b="$3" 'index($0, a) && !x { x = NR } index($0, b) && !y { y = NR } END { exit !(x && y && x < y) }' \
        /opt/app/docker-entrypoint.sh && report "start: $1" yes yes || report "start: $1" yes no
}
before "directory before the rights"   'chmod 750 "$MI_DIR"'       'access.sh start'
before "rights before own rules"       'access.sh start'           './fw-rules.sh'
before "rights before the first client" 'access.sh start'          'exec /usr/sbin/openvpn'
before "loop before OpenVPN"           'access.sh watch &'         'exec /usr/sbin/openvpn'

[ "$FAILED" = 0 ] && echo "All tests passed"
exit "$FAILED"

#!/bin/bash
# Unit tests for bin/check-config.sh, bin/check-vars.sh and bin/oath.sh, started by run.sh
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

[ "$FAILED" = 0 ] && echo "All tests passed"
exit "$FAILED"

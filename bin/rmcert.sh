#!/bin/bash
# Removes a revoked client from the list of openvpn-ui, and its files: rmcert.sh NAME
. "$(dirname "$0")/pki.sh"
RECORDS=$(records)
[ -n "$RECORDS" ] || die "$NAME does not exist"
! grep -q '^V' <<< "$RECORDS" || die "$NAME has a valid certificate. Revoke it first."

TFA_NAME=$(CN="/CN=$NAME/" awk -F '\t' 'index($6, ENVIRON["CN"]) && sub(/.*\/2FAName=/, "", $6) { name = $6 } END { print name }' "$INDEX")
# The records stay, because the revocation list only has the serials of index.txt
while read -r _ serial; do annotate "$serial" /removed=1; done <<< "$RECORDS"
rm -f "$PROFILE" "$OPENVPN_DIR/clients/$NAME.png"
if [ -f "$OATH_SECRETS" ]; then
    REST=$(TFA_NAME="$TFA_NAME" awk -F : '$1 != ENVIRON["TFA_NAME"]' "$OATH_SECRETS")
    echo "$REST" > "$OATH_SECRETS" # in place, keeps owner and mode
fi
echo "Removed $NAME"

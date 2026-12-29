#!/bin/bash
# Creates a second factor for an existing certificate: oath-sec-gen.sh TFA_NAME
. "$(dirname "$0")/common.sh"
need_free_tfa_name "$1"
add_second_factor "$1" "$1"

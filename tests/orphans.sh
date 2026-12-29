#!/bin/bash
# Takes the place of docker-entrypoint.sh, started by run.sh. Prints how many finished processes are left.
# BusyBox timeout leaves a helper behind that loses its parent, as in bin/access.sh.
for _ in 1 2 3; do timeout 1 true; done
(sleep 3; cat /proc/[0-9]*/stat 2> /dev/null | grep -c '^[0-9]* (timeout) Z') &
exec sleep 4 # like OpenVPN, does not care about processes that it did not start

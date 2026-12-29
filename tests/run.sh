#!/bin/bash
# Usage: tests/run.sh IMAGE
cd "$(dirname "$0")" || exit 1
IMAGE=${1:?image missing}

# openvpn-ui shows this file, so it must be the version of the image
FILE=$(docker run --rm --network none --entrypoint cat "$IMAGE" /opt/app/version)
LABEL=$(docker image inspect --format '{{.Config.Labels.version}}' "$IMAGE")
if [ -z "$FILE" ] || [ "$FILE" != "$LABEL" ]; then
    echo "FAIL  version file is '$FILE', the label is '$LABEL'"
    exit 1
fi
echo "ok    version file: $FILE"

REPO=$(dirname "$PWD")

# The other tests replace the entrypoint, this one keeps it and only replaces the script behind it
LEFT=$(docker run --rm --network none -v "$PWD/orphans.sh:/opt/app/docker-entrypoint.sh:ro" "$IMAGE")
if [ "$LEFT" != 0 ]; then
    echo "FAIL  processes without a parent are not removed (expected 0, got $LEFT)"
    exit 1
fi
echo "ok    processes without a parent are removed"

run() { # test, options of docker, --, arguments of the test
    local test=$1 options=(); shift
    while [ "$1" != -- ]; do options+=("$1"); shift; done
    docker run --rm --network none "${options[@]}" --entrypoint bash -v "$REPO:/repo:ro" "$IMAGE" "/repo/tests/$test" "${@:2}"
}
LOGS=$(mktemp -d)
trap 'rm -r "$LOGS"' EXIT
# The firewall rules need NET_ADMIN. They only apply to the network of this container.
run container.sh --cap-add NET_ADMIN -- > "$LOGS/1" 2>&1 & JOBS=($!)
run certificates.sh -- > "$LOGS/2" 2>&1 & JOBS+=($!)
run backup.sh -- /repo/backup.sh > "$LOGS/3" 2>&1 & JOBS+=($!)
FAILED=0
for job in "${JOBS[@]}"; do wait "$job" || FAILED=1; done
cat "$LOGS"/*
exit $FAILED

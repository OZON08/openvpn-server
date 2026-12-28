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

# The firewall rules need NET_ADMIN. They only apply to the network of this container.
exec docker run --rm --network none --cap-add NET_ADMIN --entrypoint bash -v "$PWD/container.sh:/container.sh:ro" "$IMAGE" /container.sh

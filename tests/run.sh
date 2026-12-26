#!/bin/bash
# Usage: tests/run.sh IMAGE
cd "$(dirname "$0")" || exit 1
exec docker run --rm --network none --entrypoint bash -v "$PWD/container.sh:/container.sh:ro" "${1:?image missing}" /container.sh

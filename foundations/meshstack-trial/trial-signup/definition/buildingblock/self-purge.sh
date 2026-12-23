#!/usr/bin/env bash
# Deletes this building block, $BUILDING_BLOCK_UUID, from inside its own run. The definition's
# deletion mode PURGE makes that delete run no teardown, and meshStack allows it while the run is in
# progress. Authenticates with MESHSTACK_API_KEY and MESHSTACK_API_SECRET, which the definition sets.
set -euo pipefail

: "${BUILDING_BLOCK_UUID:?}"

meshstack api -X DELETE "/api/meshobjects/meshbuildingblocks/${BUILDING_BLOCK_UUID}" >/dev/null
echo "Purged building block ${BUILDING_BLOCK_UUID}."

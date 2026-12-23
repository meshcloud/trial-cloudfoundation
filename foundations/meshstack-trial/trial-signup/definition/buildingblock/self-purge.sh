#!/usr/bin/env bash
# Deletes this building block, $BUILDING_BLOCK_UUID, from inside its own run. The definition's
# deletion mode PURGE makes that delete run no teardown, and meshStack allows it while the run is in
# progress. Authenticates with MESHSTACK_API_KEY and MESHSTACK_API_SECRET, which the definition sets.
set -euo pipefail

: "${BUILDING_BLOCK_UUID:?}"

for attempt in 1 2 3 4 5 6; do
  if meshstack api -X DELETE "/api/meshobjects/meshbuildingblocks/${BUILDING_BLOCK_UUID}" >/dev/null; then
    echo "Purged building block ${BUILDING_BLOCK_UUID}."
    exit 0
  fi
  echo "Attempt ${attempt} to purge building block ${BUILDING_BLOCK_UUID} failed, retrying in 10s." >&2
  sleep 10
done
echo "Could not purge building block ${BUILDING_BLOCK_UUID}. Its workspace building block and meshUser are gone; the next run retries." >&2
exit 1

#!/usr/bin/env bash
# Creates a trial the way the signup app did before the Trial Signup building block, adopts it twice
# (the second run must change nothing), then deletes the Trial Signup building block and checks that
# workspace and meshUser are gone. Runs against try.meshstack.io for about 15 minutes.
set -euo pipefail

export MESHSTACK_PROFILE=${MESHSTACK_PROFILE:-try.meshstack.io}
export MESHSTACK_SKIP_VERSION_CHECK=true
unset MESHSTACK_WORKSPACE MESHSTACK_API_KEY MESHSTACK_API_SECRET MESHSTACK_API_TOKEN

here=$(cd "$(dirname "$0")" && pwd)
admin=cloudfoundation-admin
owner=meshcloud
run_id=$(date -u +%y%m%d%H%M)$(LC_ALL=C tr -dc a-z0-9 </dev/urandom | head -c 3)
username="janny+adopt${run_id}@meshcloud.io"
ws="e2e-$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')-e2e"
trial_end=$(date -u -d '+30 days' +%F)
old_binding=$(cat /proc/sys/kernel/random/uuid)

log() { echo "e2e: $*" >&2; }
fail() {
  log "FAILED: $*"
  exit 1
}
admin_api() { meshstack api "$@" -w "$admin"; }
exists() { admin_api "$1" >/dev/null 2>&1; }

log "old trial: workspace $ws, user $username"

jq -n --arg u "$username" --arg ws "$ws" '{metadata: {name: $u},
  spec: {email: $u, firstName: "Janny", lastName: "Adopt", euid: $u, tags: {"trial-workspace": [$ws]}}}' |
  admin_api -X POST /api/meshobjects/meshusers --request-json - >/dev/null
jq -n --arg ws "$ws" --arg end "$trial_end" '{metadata: {name: $ws, tags: {TrialEnd: [$end], Referrer: ["e2e"]}},
  spec: {displayName: "e2e", platformBuilderAccessEnabled: true}}' |
  admin_api -X POST /api/meshobjects/meshworkspaces --request-json - >/dev/null
jq -n --arg ws "$ws" --arg end "$trial_end" '{metadata: {name: "\($ws)-payment-method", ownedByWorkspace: $ws},
  spec: {displayName: "e2e Budget", amount: 300, expirationDate: $end}}' |
  admin_api -X POST /api/meshobjects/meshpaymentmethods --request-json - >/dev/null
jq -n --arg ws "$ws" --arg u "$username" --arg b "$old_binding" '{metadata: {name: $b},
  targetRef: {name: $ws}, subject: {name: $u}, roleRef: {name: "Workspace Owner"}}' |
  admin_api -X POST /api/meshobjects/meshworkspacebindings/userbindings --request-json - >/dev/null

user_uuid=$(admin_api "/api/meshobjects/meshusers/$(jq -rn --arg u "$username" '$u|@uri')" | jq -r .metadata.uuid)
ws_created=$(admin_api "/api/meshobjects/meshworkspaces/$ws" | jq -r .metadata.createdOn)

"$here/adopt.sh" "$ws"
log "second run, must change nothing"
"$here/adopt.sh" "$ws"

[[ $(admin_api "/api/meshobjects/meshusers/$(jq -rn --arg u "$username" '$u|@uri')" | jq -r .metadata.uuid) == "$user_uuid" ]] ||
  fail "the meshUser was recreated"
[[ $(admin_api "/api/meshobjects/meshworkspaces/$ws" | jq -r .metadata.createdOn) == "$ws_created" ]] ||
  fail "the workspace was recreated"
bindings=$(admin_api "/api/meshobjects/meshworkspacebindings/userbindings?workspaceIdentifier=$ws" |
  jq -c '[._embedded.meshWorkspaceUserBindings[]? | {name: .metadata.name, user: .subject.name, role: .roleRef.name}]')
jq -e --arg ws "$ws" --arg u "$username" '. == [{name: "\($ws)-owner", user: $u, role: "Workspace Owner"}]' <<<"$bindings" >/dev/null ||
  fail "unexpected bindings $bindings"
tags=$(admin_api "/api/meshobjects/meshworkspaces/$ws" | jq -c .metadata.tags)
jq -e --arg end "$trial_end" '. == {TrialEnd: [$end], Referrer: ["e2e"]}' <<<"$tags" >/dev/null || fail "unexpected tags $tags"

parent=$(meshstack bb list -w "$owner" --limit unlimited -o ndjson |
  jq -r --arg ws "$ws" 'select(.spec.inputs.adopt_workspace_identifier.value == $ws and .status.lifecycle.state == "ACTIVE") | .metadata.uuid')
log "deleting Trial Signup building block $parent"
meshstack api -X DELETE "/api/meshobjects/meshbuildingblocks/$parent" -w "$owner" >/dev/null
for _ in $(seq 120); do
  state=$(meshstack api "/api/meshobjects/meshbuildingblocks/$parent" -w "$owner" 2>/dev/null | jq -r .status.lifecycle.state) || state=GONE
  [[ $state == DELETED || $state == GONE ]] && break
  sleep 15
done
[[ $state == DELETED || $state == GONE ]] || fail "Trial Signup building block $parent is still $state"
! exists "/api/meshobjects/meshworkspaces/$ws" || fail "workspace $ws remains"
! exists "/api/meshobjects/meshusers/$(jq -rn --arg u "$username" '$u|@uri')" || fail "meshUser $username remains"
log "passed"

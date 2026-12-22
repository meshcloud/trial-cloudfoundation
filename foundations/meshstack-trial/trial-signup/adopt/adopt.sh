#!/usr/bin/env bash
# Brings one trial that the signup app created before the Trial Signup building block under such a
# building block. See README.md.
set -euo pipefail

usage() {
  echo "Usage: $0 [--dry-run] <workspace-identifier>" >&2
  exit 2
}

dry_run=false
case "${1:-}" in
--dry-run) dry_run=true; shift ;;
-*) usage ;;
esac
[[ $# -eq 1 ]] || usage
ws=$1

export MESHSTACK_PROFILE=${MESHSTACK_PROFILE:-try.meshstack.io}
export MESHSTACK_SKIP_VERSION_CHECK=true
unset MESHSTACK_WORKSPACE MESHSTACK_API_KEY MESHSTACK_API_SECRET MESHSTACK_API_TOKEN

# A browser login has admin rights only in the admin workspace. The building blocks live in meshcloud,
# and their drafts are orderable only there.
admin=cloudfoundation-admin
endpoint=https://api.try.meshstack.io
owner=meshcloud
parent_definition=2dba1aaa-d33b-4767-87b8-372058cd8b7a
child_definition=8d1b0a49-e719-40f7-b69d-14df610be24b
university_definition=c69625fa-e9e8-47eb-aa02-e836c6431aaf

log() { echo "adopt $ws: $*" >&2; }
fail() {
  log "$*"
  exit 1
}

admin_api() { meshstack api "$@" -w "$admin"; }

list_all() {
  local path=$1 embedded=$2 page=0 sep
  [[ $path == *\?* ]] && sep='&' || sep='?'
  while :; do
    local body
    body=$(admin_api "${path}${sep}page=${page}&size=100")
    jq -c --arg e "$embedded" '._embedded[$e][]?' <<<"$body"
    [[ $(jq '.page.number + 1 >= .page.totalPages' <<<"$body") == true ]] && break
    page=$((page + 1))
  done
}

building_block() { meshstack api "/api/meshobjects/meshbuildingblocks/$1" -w "$owner"; }

# Ends with the block's run; a failed run is for the caller to judge.
wait_for_run() {
  meshstack bb wait "$1" -w "$owner" >/dev/null 2>&1 || true
}

active_blocks_of() {
  local versions
  versions=$(meshstack bbdv list --definition "$1" -o ndjson | jq -s -c 'map(.metadata.uuid)')
  meshstack bb list -w "$owner" --limit unlimited -o ndjson |
    jq -c --argjson v "$versions" --arg o "$owner" '
      select(.metadata.ownedByWorkspace == $o and .status.lifecycle.state == "ACTIVE"
             and (.spec.buildingBlockDefinitionVersionRef.uuid | IN($v[])))'
}

# --- The old trial ---------------------------------------------------------------------------------

workspace=$(admin_api "/api/meshobjects/meshworkspaces/$ws") || fail "workspace not found"
trial_end=$(jq -r '.metadata.tags.TrialEnd[0] // empty' <<<"$workspace")
[[ -n $trial_end ]] || fail "no TrialEnd tag, so the signup app did not create it"
case $(jq -c '.metadata.tags.Company // []' <<<"$workspace") in
'[]') variant=trial ;;
'["stackit-university"]') variant=stackit-university ;;
*) fail "has an unknown Company tag" ;;
esac

# A stackit-university trial has its own workspace starterkit building block. Its state moves over
# whole: workspace, payment method, STACKIT project, tenant, tenant building block and bindings.
if [[ $variant == stackit-university ]]; then
  old_block=$(active_blocks_of "$university_definition" |
    jq -s -c --arg ws "$ws" 'map(select(.status.outputs.workspace_identifier.value == $ws))')
  [[ $(jq length <<<"$old_block") == 1 ]] || fail "expected one STACKIT University building block, found $(jq length <<<"$old_block")"
  old_block=$(jq -c '.[0]' <<<"$old_block")
  old_uuid=$(jq -r .metadata.uuid <<<"$old_block")
  old_state=$(meshstack bb tfstate show "$old_uuid" -w "$owner")
  created=$(jq -r '[.resources[] | select(.type == "time_static")][0].instances[0].attributes.rfc3339 // empty' <<<"$old_state")
  [[ -n $created ]] || fail "STACKIT University building block $old_uuid has no time_static in its state"
  trial_days=$(jq -r .spec.inputs.workspace_ttl_days.value <<<"$old_block")
  # The Trial Signup building block always names the project stackit-university; another name would replace it.
  old_project=$(jq -r .spec.inputs.project_identifier.value <<<"$old_block")
  [[ $old_project == stackit-university ]] || fail "its STACKIT project is $old_project, and the Trial Signup building block would replace it"
  log "STACKIT University building block $old_uuid"
else
  created=$(jq -r '.metadata.createdOn | sub("\\.[0-9]+"; "")' <<<"$workspace")
  trial_days=$((($(date -u -d "$trial_end" +%s) - $(date -u -d "${created%%T*}" +%s)) / 86400))
fi
((trial_days >= 0)) || fail "TrialEnd $trial_end lies before the creation $created"
expired=false
[[ $(date -u +%F) > $trial_end ]] && expired=true
[[ $variant == stackit-university && $expired == true ]] && fail "expired; its own building block destroys it"

owner_bindings=$(admin_api "/api/meshobjects/meshworkspacebindings/userbindings?workspaceIdentifier=$ws&workspaceRole=Workspace%20Owner" |
  jq -c '[._embedded.meshWorkspaceUserBindings[]? | {name: .metadata.name, user: .subject.name}]')
tagged_users=$(list_all /api/meshobjects/meshusers meshUsers |
  jq -s -c --arg ws "$ws" 'map(select(.spec.tags["trial-workspace"] // [] | index($ws)))')
candidates=$(jq -n -c --argjson b "$owner_bindings" --argjson u "$tagged_users" '$b | map(.user) + ($u | map(.metadata.name)) | unique')
[[ $(jq length <<<"$candidates") == 1 ]] ||
  fail "expected one trial user (owner binding or trial-workspace tag), found $candidates"
username=$(jq -r '.[0]' <<<"$candidates")
[[ $variant == trial || $username == $(jq -r .spec.inputs.workspace_owner_username.value <<<"$old_block") ]] ||
  fail "trial user $username is not the owner of STACKIT University building block $old_uuid"
user=$(admin_api "/api/meshobjects/meshusers/$(jq -rn --arg u "$username" '$u|@uri')") || fail "meshUser $username not found"
old_binding=$(jq -r --arg u "$username" 'map(select(.user == $u))[0].name // empty' <<<"$owner_bindings")
payment_method=$(admin_api "/api/meshobjects/meshpaymentmethods?workspaceIdentifier=$ws" |
  jq -r --arg n "$ws-payment-method" '._embedded.meshPaymentMethods[]? | select(.metadata.name == $n) | .metadata.name')

user_input=$(jq -c --argjson w "$workspace" '{
    username: .metadata.name, email: .spec.email, first_name: .spec.firstName, last_name: .spec.lastName,
    company_name: $w.spec.displayName}
  + ($w.metadata.tags.Referrer[0] // null | if . then {referrer: .} else {} end)' <<<"$user")

log "user $username, created $created, TrialEnd $trial_end (trial_days $trial_days, expired $expired)"
log "owner binding ${old_binding:-none}, payment method ${payment_method:-none}"

# --- The parent ------------------------------------------------------------------------------------

parents=$(active_blocks_of "$parent_definition" |
  jq -s -c --arg u "$username" 'map(select(.spec.inputs.user.value | fromjson | .username == $u))')
case $(jq length <<<"$parents") in
0) parent= ;;
1) parent=$(jq -r '.[0].metadata.uuid' <<<"$parents") ;;
*) fail "several Trial Signup building blocks for $username" ;;
esac
if [[ -n $parent ]]; then
  adopted=$(jq -r '.[0].spec.inputs.adopt_workspace_identifier.value // empty' <<<"$parents")
  [[ $adopted == "$ws" ]] || fail "$username already has the Trial Signup building block $parent for another workspace"
  log "Trial Signup building block $parent exists"
fi

if [[ -z $parent ]]; then
  version=$(meshstack bbdv list --definition "$parent_definition" -o ndjson | jq -s -r 'max_by(.spec.versionNumber).metadata.uuid')
  order=$(jq -n -c --arg v "$version" --arg o "$owner" --arg ws "$ws" --argjson user "$user_input" --argjson days "$trial_days" --arg variant "$variant" '{
    kind: "meshBuildingBlock",
    metadata: {ownedByWorkspace: $o},
    spec: {
      displayName: $user.username,
      buildingBlockDefinitionVersionRef: {kind: "meshBuildingBlockDefinitionVersion", uuid: $v},
      targetRef: {kind: "meshWorkspace", name: $o},
      parentBuildingBlockRefs: [],
      inputs: {
        user: {value: ($user | tojson)},
        trial_days: {value: $days},
        variant: {value: $variant},
        adopt_workspace_identifier: {value: $ws}}}}')
  if $dry_run; then
    log "would order the Trial Signup building block: $order"
    if [[ $variant == stackit-university ]]; then
      log "would then move the state of STACKIT University building block $old_uuid into the new workspace building block and delete $old_uuid"
    else
      log "would then import workspace, ${payment_method:+payment method, }${old_binding:+owner binding, }creation time $created and the meshUser into the new building blocks"
    fi
    exit 0
  fi
  parent=$(meshstack api -X POST /api/meshobjects/meshbuildingblocks -w "$owner" --request-json - <<<"$order" | jq -r .metadata.uuid)
  log "ordered Trial Signup building block $parent"
fi

# Its first run fails once the child finds the workspace taken.
wait_for_run "$parent"

child=$(active_blocks_of "$child_definition" | jq -s -r --arg ws "$ws" 'map(select(.spec.displayName == $ws))[0].metadata.uuid // empty')
[[ -n $child ]] || fail "the Trial Signup building block $parent ordered no workspace building block; see its run"
log "workspace building block $child"
wait_for_run "$child"

# --- Child handover --------------------------------------------------------------------------------

child_block=$(building_block "$child")
child_version=$(meshstack bbdv list --definition "$child_definition" -o ndjson |
  jq -c --arg v "$(jq -r .spec.buildingBlockDefinitionVersionRef.uuid <<<"$child_block")" 'select(.metadata.uuid == $v)')
impl=$(jq -c .spec.implementation.terraform <<<"$child_version")

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
git -C "$work" init -q
git -C "$work" fetch -q --depth 1 "$(jq -r .repositoryUrl <<<"$impl")" "$(jq -r .refName <<<"$impl")"
git -C "$work" checkout -q FETCH_HEAD
module="$work/$(jq -r .repositoryPath <<<"$impl")"

# The run's inputs as variables; environment inputs configure the provider, which exec does here.
jq -n --argjson b "$child_block" --argjson v "$child_version" '
  ($v.spec.inputs | with_entries(select(.value.isEnvironment)) | keys) as $env
  | $b.spec.inputs | with_entries(select(.key | IN($env[]) or startswith("MESHSTACK_") | not))
  | map_values(if (.valueType == "JSON" or .valueType == "CODE") and (.value | type) == "string" then .value | fromjson else .value end)
' >"$module/zz_adopt.auto.tfvars.json"
# exec reads the state as meshcloud, which owns the definition, and hands the provider its own token
# for meshcloud. The provider needs admin rights, so it gets the CLI profile's login in the admin
# workspace.
cat >"$module/zz_adopt_override.tf" <<EOF
provider "meshstack" {
  endpoint  = "$endpoint"
  workspace = "$admin"
}
EOF

child_tofu() {
  local mode=$1
  shift
  (cd "$module" && meshstack bb tfstate exec "$child" -w "$owner" --mode "$mode" --override-backend -- \
    env -u MESHSTACK_API_TOKEN -u MESHSTACK_ENDPOINT -u MESHSTACK_PROFILE tofu "$@")
}

child_tofu read init -input=false -no-color >/dev/null

in_state() { grep -qx "$1" <<<"$(child_tofu read state list -no-color)"; }

import_once() {
  in_state "$1" && return
  if $dry_run; then
    log "would import $1 from $2"
    return
  fi
  child_tofu readwrite import -input=false -no-color "$1" "$2" >/dev/null
  log "imported $1 from $2"
}

if [[ $variant == stackit-university ]]; then
  if ! in_state meshstack_workspace.this; then
    if $dry_run; then
      log "would move the state of STACKIT University building block $old_uuid"
    else
      cp_backup="adopt-$old_uuid.tfstate"
      [[ -e $cp_backup ]] || printf '%s\n' "$old_state" >"$cp_backup"
      child_tofu read state pull |
        jq --argjson old "$old_state" '{lineage, serial: (.serial + 1)} as $c | $old | .lineage = $c.lineage | .serial = $c.serial' >"$work/state.json"
      child_tofu readwrite state push -no-color "$work/state.json" >/dev/null
      log "moved the state of STACKIT University building block $old_uuid (backup $cp_backup)"
    fi
  fi
else
  # tofu import knows no plantimestamp(), and every resource has to be enabled, also for an expired trial.
  echo 'locals { expired = false }' >"$module/zz_adopt_import_override.tf"
  import_once meshstack_workspace.this "$ws"
  [[ -n $payment_method ]] && import_once meshstack_payment_method.this "$ws.$payment_method"
  [[ -n $old_binding ]] && import_once meshstack_workspace_user_binding.owner "$old_binding"
fi

time_static() {
  child_tofu read state pull | jq -c '[.resources[]? | select(.type == "time_static") | .instances[0].attributes][0] // {}'
}
if [[ $(time_static | jq -r .rfc3339) != "$created" ]]; then
  if $dry_run; then
    log "would set time_static.created to $created"
  else
    in_state time_static.created && child_tofu readwrite state rm -no-color time_static.created >/dev/null
    child_tofu readwrite import -input=false -no-color time_static.created "$created" >/dev/null
    log "set time_static.created to $created"
  fi
fi
# Import sets triggers to {}, which the unset triggers in the module would replace.
if ! $dry_run && [[ $(time_static | jq -c .triggers) != null ]]; then
  child_tofu read state pull |
    jq '(.resources[] | select(.type == "time_static") | .instances[0].attributes.triggers) = null | .serial += 1' >"$work/state.json"
  child_tofu readwrite state push -no-color "$work/state.json" >/dev/null
fi

rm -f "$module/zz_adopt_import_override.tf"
$dry_run && exit 0

# Only what an adoption brings: the binding gets the starterkit's name, tags and dates follow the
# inputs. An expired trial is destroyed.
child_tofu read plan -input=false -no-color -lock=false -out="$work/plan" >/dev/null
unexpected=$(child_tofu read show -json "$work/plan" | jq -r --argjson expired "$expired" --arg variant "$variant" '
  .resource_changes[] | {address, actions: (.change.actions | join(","))}
  | select(.actions != "no-op")
  | select(if $variant == "stackit-university" then
             (.actions == "update" and (.address | startswith("meshstack_")))
             or .address == "terraform_data.workspace_contents" and .actions == "create"
             | not
           elif $expired then .actions != "delete"
           else (.address | IN("meshstack_workspace.this", "meshstack_payment_method.this")) and .actions == "update"
             or .address == "meshstack_workspace_user_binding.owner" and (.actions | IN("update", "create", "delete,create", "create,delete"))
             or .address == "terraform_data.workspace_contents" and .actions == "create"
             | not end)
  | "\(.address): \(.actions)"')
[[ -z $unexpected ]] || fail "unexpected changes in workspace building block $child:"$'\n'"$unexpected"

if [[ $(jq -r .status.healthStatus <<<"$(building_block "$child")") != SUCCEEDED ]] ||
  ! child_tofu read plan -input=false -no-color -lock=false -detailed-exitcode >/dev/null; then
  log "running workspace building block $child"
  meshstack bb trigger-run "$child" -w "$owner" --wait >/dev/null || fail "the run of workspace building block $child failed"
fi
child_tofu read plan -input=false -no-color -lock=false -detailed-exitcode >/dev/null ||
  fail "workspace building block $child still plans changes after its run"

# --- Parent run ------------------------------------------------------------------------------------

parent_state=$(meshstack bb tfstate show "$parent" -w "$owner")
jq -e '[.resources[] | select(.mode == "managed") | select(.type == "meshstack_user" or .type == "meshstack_building_block")
        | select(all(.instances[]; .status != "tainted"))] | length == 2' <<<"$parent_state" >/dev/null ||
  fail "Trial Signup building block $parent lacks its meshUser or workspace building block, or one is tainted"

parent_block=$(building_block "$parent")
outputs() { jq -c '.status.outputs // {} | map_values(.value)' <<<"$1"; }
expected=$(jq -n -c --arg ws "$ws" --arg end "$trial_end" '{workspace_identifier: $ws, workspace_expiry_date: $end}')
if [[ $(jq -r .status.healthStatus <<<"$parent_block") != SUCCEEDED ]] ||
  ! jq -e --argjson e "$expected" 'contains($e)' <<<"$(outputs "$parent_block")" >/dev/null; then
  log "running Trial Signup building block $parent"
  meshstack bb trigger-run "$parent" -w "$owner" --wait >/dev/null || fail "the run of Trial Signup building block $parent failed"
  parent_block=$(building_block "$parent")
fi
jq -e --argjson e "$expected" 'contains($e)' <<<"$(outputs "$parent_block")" >/dev/null ||
  fail "Trial Signup building block $parent outputs $(outputs "$parent_block"), expected $expected"

# --- The old STACKIT University building block ------------------------------------------------------

if [[ $variant == stackit-university ]] && [[ -n $(meshstack bb tfstate show "$old_uuid" -w "$owner" | jq -r '.resources[]?.type') ]]; then
  # Its destroy must find nothing, or it would remove what the workspace building block now manages.
  old_dir="$work/old"
  mkdir -p "$old_dir"
  old_tofu() {
    local mode=$1
    shift
    (cd "$old_dir" && meshstack bb tfstate exec "$old_uuid" -w "$owner" --mode "$mode" --override-backend -- tofu "$@")
  }
  old_tofu read init -input=false -no-color >/dev/null
  old_tofu read state pull | jq '.resources = [] | .serial += 1' >"$work/old.json"
  old_tofu readwrite state push -no-color "$work/old.json" >/dev/null
  log "emptied the state of STACKIT University building block $old_uuid"
fi
if [[ $variant == stackit-university ]] && [[ $(building_block "$old_uuid" 2>/dev/null | jq -r .status.lifecycle.state) == ACTIVE ]]; then
  meshstack api -X DELETE "/api/meshobjects/meshbuildingblocks/$old_uuid" -w "$owner" >/dev/null
  log "deleted STACKIT University building block $old_uuid"
fi

log "adopted by Trial Signup building block $parent (workspace building block $child)"

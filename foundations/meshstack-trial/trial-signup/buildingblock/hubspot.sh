#!/usr/bin/env bash
# hubspot.sh signup | trial-expired
#
# The HubSpot calls of a trial: the contact, deal and onboarding sequence at signup, and the "trial
# expired" sequence after the end date. Both find the contact by its trial_workspaceid.
# With DRY_RUN=true or without HUBSPOT_ACCESS_TOKEN it prints each request and sends nothing.
set -euo pipefail
shopt -s inherit_errexit

: "${WORKSPACE_IDENTIFIER:?}" "${HUBSPOT_USER_ID:?}" "${HUBSPOT_SENDER_EMAIL:?}"
case ${1:-} in
  signup)
    : "${EMAIL:?}" "${FIRST_NAME:?}" "${LAST_NAME:?}" "${COMPANY:?}"
    : "${HUBSPOT_DEAL_PIPELINE:?}" "${HUBSPOT_DEAL_STAGE:?}" "${HUBSPOT_ONBOARDING_SEQUENCE_ID:?}"
    ;;
  trial-expired)
    : "${HUBSPOT_TRIAL_EXPIRED_SEQUENCE_ID:?}"
    ;;
  *) echo "usage: $0 signup|trial-expired" >&2; exit 2 ;;
esac

api=https://api.hubapi.com
dry_run=false
if [[ ${DRY_RUN:-false} == true || -z ${HUBSPOT_ACCESS_TOKEN:-} ]]; then
  dry_run=true
fi

# request <method> <path> [body]: prints the response body. Fails on an HTTP error, except 409, which
# the caller handles. A dry run prints the request and an empty response.
request() {
  local method=$1 path=$2 body=${3:-} response status
  if [[ ${dry_run} == true ]]; then
    echo "DRY RUN ${method} ${api}${path} ${body}" >&2
    return 0
  fi
  response=$(curl -sS -X "${method}" -w '\n%{http_code}' \
    -H @<(printf 'Authorization: Bearer %s\n' "${HUBSPOT_ACCESS_TOKEN}") \
    -H 'Content-Type: application/json' -H 'Accept: application/json' \
    ${body:+--data-binary "${body}"} "${api}${path}")
  status=${response##*$'\n'}
  response=${response%$'\n'*}
  echo "HubSpot ${method} ${path} -> ${status}" >&2
  if [[ ${status} != 2?? && ${status} != 409 ]]; then
    echo "HubSpot ${method} ${path} failed: ${response}" >&2
    return 1
  fi
  printf '%s' "${response}"
}

find_contact() {
  local body
  body=$(jq -nc --arg ws "${WORKSPACE_IDENTIFIER}" '{
    filterGroups: [{filters: [{propertyName: "trial_workspaceid", operator: "EQ", value: $ws}]}],
    sorts: [], properties: ["trial_workspaceid"], limit: 100, after: 0
  }')
  request POST /crm/v3/objects/contacts/search "${body}" |
    jq -r --arg ws "${WORKSPACE_IDENTIFIER}" 'first(.results[]? | select(.properties.trial_workspaceid == $ws) | .id) // empty'
}

# Reuses a contact that exists for the email and sets its trial_workspaceid.
create_contact() {
  local body response id
  body=$(jq -nc --arg email "${EMAIL}" --arg first "${FIRST_NAME}" --arg last "${LAST_NAME}" \
    --arg company "${COMPANY}" --arg ws "${WORKSPACE_IDENTIFIER}" \
    '{properties: {email: $email, firstname: $first, lastname: $last, company: $company, trial_workspaceid: $ws}}')
  response=$(request POST /crm/v3/objects/contacts "${body}")
  if [[ ${dry_run} == true ]]; then
    echo "<contact id>"
    return 0
  fi

  id=$(jq -r '.id // empty' <<<"${response}")
  if [[ -z ${id} ]]; then
    id=$(jq -r '.message // ""' <<<"${response}" | sed -nE 's/.*Existing ID: *([0-9]+).*/\1/p')
    [[ -n ${id} ]] || { echo "HubSpot contact conflict for ${EMAIL} without an existing ID: ${response}" >&2; return 1; }
    echo "HubSpot contact ${id} already exists for ${EMAIL}" >&2
    body=$(jq -nc --arg ws "${WORKSPACE_IDENTIFIER}" '{properties: {trial_workspaceid: $ws}}')
    request PATCH "/crm/v3/objects/contacts/${id}" "${body}" >/dev/null
  fi
  echo "${id}"
}

create_deal() {
  local contact_id=$1 body
  body=$(jq -nc --arg name "${COMPANY} (Trial)" --arg pipeline "${HUBSPOT_DEAL_PIPELINE}" \
    --arg stage "${HUBSPOT_DEAL_STAGE}" --arg ws "${WORKSPACE_IDENTIFIER}" --arg contact "${contact_id}" '{
      properties: {dealname: $name, pipeline: $pipeline, dealstage: $stage, trial_workspaceid: $ws},
      associations: [{to: {id: $contact}, types: [{associationCategory: "HUBSPOT_DEFINED", associationTypeId: 3}]}]
    }')
  request POST /crm/v3/objects/deals "${body}" >/dev/null
}

enroll() {
  local contact_id=$1 sequence_id=$2 body
  body=$(jq -nc --arg contact "${contact_id}" --arg sender "${HUBSPOT_SENDER_EMAIL}" --arg sequence "${sequence_id}" \
    '{contactId: $contact, senderEmail: $sender, sequenceId: $sequence}')
  request POST "/automation/sequences/2026-03/enrollments?userId=${HUBSPOT_USER_ID}" "${body}" >/dev/null
  echo "Enrolled HubSpot contact ${contact_id} of workspace ${WORKSPACE_IDENTIFIER} in sequence ${sequence_id}"
}

signup() {
  local contact_id
  contact_id=$(find_contact)
  if [[ -n ${contact_id} ]]; then
    echo "HubSpot contact ${contact_id} of workspace ${WORKSPACE_IDENTIFIER} exists already."
    return 0
  fi
  contact_id=$(create_contact)
  create_deal "${contact_id}"
  enroll "${contact_id}" "${HUBSPOT_ONBOARDING_SEQUENCE_ID}"
}

trial_expired() {
  local contact_id
  contact_id=$(find_contact)
  if [[ ${dry_run} == true ]]; then
    contact_id=${contact_id:-<contact id>}
  elif [[ -z ${contact_id} ]]; then
    echo "Workspace ${WORKSPACE_IDENTIFIER} has no HubSpot contact, so it gets no trial expired notice."
    return 0
  fi
  enroll "${contact_id}" "${HUBSPOT_TRIAL_EXPIRED_SEQUENCE_ID}"
}

"${1//-/_}"

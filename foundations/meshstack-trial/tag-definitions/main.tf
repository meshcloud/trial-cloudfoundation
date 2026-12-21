import {
  id = "meshWorkspace.TrialEnd"
  to = meshstack_tag_definition.workspace_trial_end
}

resource "meshstack_tag_definition" "workspace_trial_end" {
  spec = {
    target_kind     = "meshWorkspace"
    key             = "TrialEnd"
    display_name    = "Trial End"
    description     = "Date when the trial period ends (ISO-8601 format: YYYY-MM-DD)."
    value_type      = { string = { validation_regex = "\\d{4}-\\d{2}-\\d{2}" } }
    replication_key = "TrialEnd"
    sort_order      = 9999
    mandatory       = false
    immutable       = false
    restricted      = true
  }
}

import {
  id = "meshWorkspace.Referrer"
  to = meshstack_tag_definition.workspace_referrer
}

resource "meshstack_tag_definition" "workspace_referrer" {
  spec = {
    target_kind  = "meshWorkspace"
    key          = "Referrer"
    display_name = "Referrer"
    description  = "Email address of the person who referred this trial sign-up."
    value_type   = { string = {} }
    sort_order   = 9999
    mandatory    = false
    immutable    = false
    restricted   = true
  }
}

import {
  id = "meshWorkspace.Company"
  to = meshstack_tag_definition.workspace_company
}

resource "meshstack_tag_definition" "workspace_company" {
  spec = {
    target_kind  = "meshWorkspace"
    key          = "Company"
    display_name = "Company"
    description  = "Identifies the company this workspace belongs to. Policies use this tag to control which BuildingBlockDefinitions and LandingZones are available to the workspace. Accepts any free-text value; set by operators only."
    value_type   = { string = {} }
    sort_order   = 9999
    mandatory    = false
    immutable    = false
    restricted   = true
  }
}

import {
  id = "meshBuildingBlockDefinition.Company"
  to = meshstack_tag_definition.building_block_definition_company
}

resource "meshstack_tag_definition" "building_block_definition_company" {
  spec = {
    target_kind  = "meshBuildingBlockDefinition"
    key          = "Company"
    display_name = "Company"
    description  = "Designates the company this BuildingBlockDefinition is intended for. A workspace can only see and consume this definition when its Company tag matches this value. The value must be set explicitly for the policy to take effect."
    value_type   = { single_select = { options = ["stackit-university"] } }
    sort_order   = 9999
    mandatory    = false
    immutable    = false
    restricted   = true
  }
}

import {
  id = "meshLandingZone.Company"
  to = meshstack_tag_definition.landing_zone_company
}

resource "meshstack_tag_definition" "landing_zone_company" {
  spec = {
    target_kind  = "meshLandingZone"
    key          = "Company"
    display_name = "Company"
    description  = "Designates the company this LandingZone is intended for. A workspace can only use this LandingZone when its Company tag matches this value. The value must be set explicitly for the policy to take effect."
    value_type   = { single_select = { options = ["stackit-university"] } }
    sort_order   = 9999
    mandatory    = false
    immutable    = false
    restricted   = true
  }
}

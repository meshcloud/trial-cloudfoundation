variable "hub" {
  type = object({
    git_ref   = string
    bbd_draft = bool
  })
}

# Registered by the STACKIT sandbox landing zone in platforms/stackit/sandbox-landingzone.
data "meshstack_building_block_definition" "stackit_project" {
  metadata = { uuid = "0e4ebeb3-b893-446a-b52a-3ab0c8294d71" }
}

module "workspace_starterkit" {
  source = "github.com/meshcloud/meshstack-hub//modules/meshstack/workspace-starterkit?ref=${var.hub.git_ref}"

  meshstack = {
    owning_workspace_identifier = "meshcloud"
    tags = {
      # The "Restrict BuildingBlockDefinitions by Company" policy refuses a definition in meshcloud without it.
      building_block = { Company = ["stackit-university"] }
      # The trial signup building block sets Company per variant through the workspace options.
      workspace      = {}
      payment_method = {}
      project        = {}
    }
  }

  hub = var.hub

  bbd_display_name = "Trial Signup Workspace"
  bbd_description  = "Workspace of a try.meshstack.io trial, ordered by the Trial Signup building block. Edit the trial on that building block: it overwrites changes made here."

  platform_uuid     = "b66e3542-5887-4d48-9f06-968dbc98d97c"
  landing_zone_name = "stackit-sandbox-default"

  # The landing zone's own definitions stay drafts, so the workspaces this creates order the release.
  tenant_building_block = {
    definition_version_ref = data.meshstack_building_block_definition.stackit_project.version_latest_release
    display_name           = "STACKIT Project"
  }

  workspace_expiry_tag_key      = "TrialEnd"
  payment_method_amount_default = 300
  enable_destroy_contents       = true
}

output "building_block_definition" {
  value = module.workspace_starterkit.building_block_definition
}

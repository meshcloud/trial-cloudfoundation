variable "test_context" {
  type = object({
    run_id = string
  })
  nullable = false
}

variable "case_suffix" {
  type        = string
  description = "Keeps the usernames of the test files apart."
}

variable "variant" {
  type = string
}

variable "trial_days" {
  type    = number
  default = 1
}

locals {
  username = "janny+${var.test_context.run_id}${var.case_suffix}@meshcloud.io"
}

# A draft is orderable only from its owning workspace.
data "meshstack_building_block_definitions" "meshcloud" {
  owned_by_workspace = "meshcloud"
}

locals {
  definition = one([
    for definition in data.meshstack_building_block_definitions.meshcloud.building_block_definitions
    : definition if definition.spec.display_name == "Trial Signup"
  ])
}

resource "meshstack_building_block" "signup" {
  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = { uuid = local.definition.version_latest.uuid }
    display_name                          = "${var.test_context.run_id}${var.case_suffix}-trial-signup"
    target_ref                            = { kind = "meshWorkspace", name = "meshcloud" }

    inputs = {
      user = { value = jsonencode(jsonencode({
        username     = local.username
        email        = local.username
        first_name   = "Janny"
        last_name    = "E2E"
        company_name = "e2e"
        referrer     = "e2e"
      })) }
      trial_days                  = { value = jsonencode(var.trial_days) }
      variant                     = { value = jsonencode(var.variant) }
      workspace_identifier_suffix = { value = jsonencode("-e2e") }
    }
  }

  timeouts = {
    create = "1h"
    update = "1h"
    delete = "1h"
  }
}

locals {
  outputs              = { for key, output in meshstack_building_block.signup.status.outputs : key => jsondecode(output.value) }
  workspace_identifier = try(local.outputs.workspace_identifier, "")
}

# depends_on reads it after each update, so a run sees the inputs its own update set.
data "meshstack_building_blocks" "workspace" {
  depends_on         = [meshstack_building_block.signup]
  owned_by_workspace = "meshcloud"
  name               = local.workspace_identifier
}

locals {
  workspace_block         = one(data.meshstack_building_blocks.workspace.building_blocks)
  workspace_options_value = local.workspace_block.all_inputs["workspace_options"].value
  workspace_options       = try(jsondecode(jsondecode(local.workspace_options_value)), jsondecode(local.workspace_options_value))
}

# Kept in state so later runs check that a switch keeps the workspace. A `run.<name>` reference in
# `variables` would do it too, but OpenTofu 1.13 then skips the cleanup without a word.
resource "terraform_data" "first_workspace_identifier" {
  input = local.workspace_identifier

  lifecycle {
    ignore_changes = [input]
  }
}

output "first_workspace_identifier" {
  value = terraform_data.first_workspace_identifier.output
}

output "signup" {
  value = {
    succeeded             = meshstack_building_block.signup.status.succeeded
    health_status         = meshstack_building_block.signup.status.health_status
    workspace_identifier  = local.workspace_identifier
    workspace_expiry_date = try(local.outputs.workspace_expiry_date, "")
  }
}

output "workspace_block" {
  value = {
    succeeded          = local.workspace_block.status.succeeded
    project_identifier = jsondecode(local.workspace_block.status.outputs["project_identifier"].value)
    options            = local.workspace_options
  }
}

output "expected_expiry_dates" {
  description = "Two, because a run straddling midnight lands a day later."
  value       = [for offset in [0, 24] : formatdate("YYYY-MM-DD", timeadd(plantimestamp(), "${offset + var.trial_days * 24}h"))]
}

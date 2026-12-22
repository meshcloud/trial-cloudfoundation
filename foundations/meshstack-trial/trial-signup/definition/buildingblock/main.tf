locals {
  university = var.variant == "stackit-university"

  adopt                = var.adopt_workspace_identifier != null
  company_slug         = trim(substr(trim(replace(lower(var.user.company_name), "/[^a-z0-9]+/", "-"), "-"), 0, 20), "-")
  workspace_identifier = local.adopt ? var.adopt_workspace_identifier : "${local.company_slug}-${random_id.workspace.hex}${var.workspace_identifier_suffix}"

  workspace_tags = merge(
    var.user.referrer == null ? {} : { Referrer = [var.user.referrer] },
    local.university ? { Company = ["stackit-university"] } : {},
  )
}

resource "random_id" "workspace" {
  byte_length = 4
}

# Earlier trials and meshPanel logins left meshUsers behind. Such a user stays unmanaged, so deleting
# this building block deletes only a user it created. An adopted trial's user counts as created here.
data "meshstack_users" "all" {}

# Planned `input` stays known, unlike `output`, and keeps the first run's answer.
resource "terraform_data" "user_existed" {
  input = !local.adopt && contains(data.meshstack_users.all.users[*].metadata.name, var.user.username)

  lifecycle {
    ignore_changes = [input]
  }
}

import {
  for_each = local.adopt ? toset([var.user.username]) : toset([])
  to       = meshstack_user.this
  id       = each.value
}

resource "meshstack_user" "this" {
  lifecycle {
    enabled = !terraform_data.user_existed.input
  }

  metadata = {
    name = var.user.username
  }

  spec = {
    email      = var.user.email
    first_name = var.user.first_name
    last_name  = var.user.last_name
    euid       = var.user.username
  }
}

# The STACKIT project stays once a run saw the stackit-university variant. Creating the "u" instance
# replaces stackit_project with the current value; deleting it does not.
resource "terraform_data" "university_seen" {
  for_each = toset(concat(["always"], local.university ? ["u"] : []))
}

resource "terraform_data" "stackit_project" {
  input = local.university

  lifecycle {
    ignore_changes       = [input]
    replace_triggered_by = [terraform_data.university_seen]
  }
}

resource "meshstack_building_block" "workspace" {
  depends_on = [meshstack_user.this]

  wait_for_completion = true

  spec = {
    building_block_definition_version_ref = { uuid = var.workspace_starterkit_version_uuid }
    display_name                          = local.workspace_identifier
    target_ref                            = { kind = "meshWorkspace", name = "meshcloud" }

    inputs = {
      workspace_identifier     = { value = jsonencode(local.workspace_identifier) }
      workspace_display_name   = { value = jsonencode(var.user.company_name) }
      workspace_ttl_days       = { value = jsonencode(var.trial_days) }
      workspace_owner_username = { value = jsonencode(var.user.username) }
      payment_method_amount    = { value = jsonencode(300) }
      # Always sent: an update that leaves it out keeps the stored value.
      project = { value = jsonencode(jsonencode(terraform_data.stackit_project.output ? {
        identifier   = "stackit-university"
        display_name = "STACKIT University"
      } : null)) }
      workspace_options = { value = jsonencode(jsonencode({
        platform_builder_access = !local.university
        destroy_contents        = true
        tags                    = local.workspace_tags
      })) }
    }
  }

  timeouts = {
    create = "1h"
    update = "1h"
    delete = "1h"
  }

  lifecycle {
    postcondition {
      condition     = self.status.succeeded
      error_message = "Workspace building block ${self.metadata.uuid} did not succeed (health status ${self.status.health_status}, action ${self.status.action}). See its run in meshPanel."
    }
  }
}

output "workspace_identifier" {
  value = local.workspace_identifier
}

output "workspace_expiry_date" {
  value = jsondecode(meshstack_building_block.workspace.status.outputs["workspace_expiry_date"].value)
}

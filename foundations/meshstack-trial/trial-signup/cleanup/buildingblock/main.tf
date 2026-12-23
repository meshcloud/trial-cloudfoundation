variable "trial_signup_definition_uuid" {
  type     = string
  nullable = false
}

variable "grace_days" {
  type     = number
  nullable = false
}

variable "e2e_grace_days" {
  type     = number
  nullable = false
}

data "meshstack_building_blocks" "trial_signups" {
  owned_by_workspace = "meshcloud"
  definition_uuid    = var.trial_signup_definition_uuid
}

locals {
  trial_signups = { for bb in data.meshstack_building_blocks.trial_signups.building_blocks : bb.metadata.uuid => {
    display_name = bb.spec.display_name
    # meshStack refuses to delete a building block during its run; the next day retries.
    in_run     = contains(["PENDING", "IN_PROGRESS"], bb.status.action)
    expiry     = try("${jsondecode(bb.status.outputs["workspace_expiry_date"].value)}T00:00:00Z", null)
    grace_days = endswith(try(jsondecode(bb.status.outputs["workspace_identifier"].value), ""), "-e2e") ? var.e2e_grace_days : var.grace_days
  } }

  due = [for uuid, signup in local.trial_signups : merge(signup, { uuid = uuid }) if !signup.in_run && try(
    timecmp(plantimestamp(), timeadd(signup.expiry, "${(signup.grace_days + 1) * 24}h")) >= 0,
    false,
  )]
  due_uuids_by_name = { for signup in local.due : signup.display_name => signup.uuid... }
  # Keyed by display name for a readable plan; a name that occurs twice gets a uuid prefix.
  deletes = merge([for name, uuids in local.due_uuids_by_name : {
    for uuid in uuids : (length(uuids) > 1 ? "${name} ${substr(uuid, 0, 8)}" : name) => { uuid = uuid }
  }]...)
}

# Once meshStack deleted the Trial Signup, the list no longer has it and the next run drops this from the state.
resource "terraform_data" "delete" {
  for_each = local.deletes

  provisioner "local-exec" {
    command = "meshstack api -X DELETE /api/meshobjects/meshbuildingblocks/${each.value.uuid} >/dev/null"
    environment = {
      MESHSTACK_SKIP_VERSION_CHECK = "true"
    }
  }
}

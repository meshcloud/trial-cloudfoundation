variable "meshstack_building_block_id" {
  type        = string
  nullable    = false
  description = "UUID of this building block, injected by the meshStack runner."
}

variable "deletion_grace_days" {
  type        = number
  nullable    = false
  description = "Days after the end date until this building block removes the workspace building block, the meshUser it created and itself."
}

# The last run's outputs: deciding from this run's child would make the child depend on itself.
data "meshstack_building_block" "self" {
  metadata = { uuid = var.meshstack_building_block_id }
}

locals {
  previous_expiry_date = try(jsondecode(data.meshstack_building_block.self.status.outputs["workspace_expiry_date"].value), "")
  previous_expiry      = can(formatdate("YYYY-MM-DD", "${local.previous_expiry_date}T00:00:00Z")) ? "${local.previous_expiry_date}T00:00:00Z" : null
  grace_days           = local.e2e ? 1 : var.deletion_grace_days

  expired = local.previous_expiry != null && timecmp(plantimestamp(), coalesce(local.previous_expiry, plantimestamp())) >= 0
  retired = local.previous_expiry != null && timecmp(plantimestamp(), timeadd(coalesce(local.previous_expiry, plantimestamp()), "${(local.grace_days + 1) * 24}h")) >= 0
}

# Created after the workspace building block and the meshUser are destroyed. The definition's deletion
# mode PURGE makes this delete run no teardown, and meshStack allows it while this run is in progress.
resource "terraform_data" "self_purge" {
  depends_on = [meshstack_building_block.workspace, meshstack_user.this]

  lifecycle {
    enabled = local.retired
  }

  provisioner "local-exec" {
    command = "meshstack api -X DELETE /api/meshobjects/meshbuildingblocks/${var.meshstack_building_block_id} >/dev/null"
    environment = {
      MESHSTACK_SKIP_VERSION_CHECK = "true"
    }
  }
}

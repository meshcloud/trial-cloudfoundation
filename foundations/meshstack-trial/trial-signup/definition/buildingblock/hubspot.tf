variable "hubspot_user_id" {
  type     = string
  nullable = false
}

variable "hubspot_sender_email" {
  type     = string
  nullable = false
}

variable "hubspot_deal_pipeline" {
  type     = string
  nullable = false
}

variable "hubspot_deal_stage" {
  type     = string
  nullable = false
}

variable "hubspot_onboarding_sequence_id" {
  type     = string
  nullable = false
}

variable "hubspot_trial_expired_sequence_id" {
  type     = string
  nullable = false
}

locals {
  # HUBSPOT_ACCESS_TOKEN comes from the definition's environment input.
  hubspot_environment = {
    DRY_RUN              = tostring(local.e2e)
    WORKSPACE_IDENTIFIER = local.workspace_identifier
    HUBSPOT_USER_ID      = var.hubspot_user_id
    HUBSPOT_SENDER_EMAIL = var.hubspot_sender_email
  }

  expiry  = try(timeadd("${jsondecode(meshstack_building_block.workspace.status.outputs["workspace_expiry_date"].value)}T00:00:00Z", "0h"), null)
  expired = try(timecmp(plantimestamp(), local.expiry) >= 0, false)
  # From the end date for 7 days, so a trial that ended long ago never gets the notice.
  trial_expired_notice_due = try(var.variant == "trial" && local.expired && timecmp(plantimestamp(), timeadd(local.expiry, "192h")) < 0, false)
}

# A later switch to trial creates no contact.
resource "terraform_data" "variant_at_signup" {
  input = var.variant

  lifecycle {
    ignore_changes = [input]
  }
}

# A workspace that has a contact already, e.g. from the signup app, or that has ended gets nothing new.
# Failing here would fail the signup the person waits for, so a HubSpot error only shows in the run log.
resource "terraform_data" "hubspot_signup" {
  depends_on = [meshstack_building_block.workspace]

  lifecycle {
    enabled = terraform_data.variant_at_signup.input == "trial"
  }

  provisioner "local-exec" {
    command = local.expired ? "true" : "bash ${path.module}/hubspot.sh signup || echo 'HubSpot signup failed, see above.' >&2"
    environment = merge(local.hubspot_environment, {
      EMAIL                          = var.user.email
      FIRST_NAME                     = var.user.first_name
      LAST_NAME                      = var.user.last_name
      COMPANY                        = var.user.company_name
      HUBSPOT_DEAL_PIPELINE          = var.hubspot_deal_pipeline
      HUBSPOT_DEAL_STAGE             = var.hubspot_deal_stage
      HUBSPOT_ONBOARDING_SEQUENCE_ID = var.hubspot_onboarding_sequence_id
    })
  }
}

# Replaced when the notice becomes due, so each end date notifies once and an extension again.
resource "terraform_data" "hubspot_trial_expired" {
  triggers_replace = {
    expiry = local.expiry
    due    = local.trial_expired_notice_due
  }

  provisioner "local-exec" {
    command = self.triggers_replace.due ? "bash ${path.module}/hubspot.sh trial-expired" : "true"
    environment = merge(local.hubspot_environment, {
      HUBSPOT_TRIAL_EXPIRED_SEQUENCE_ID = var.hubspot_trial_expired_sequence_id
    })
  }
}

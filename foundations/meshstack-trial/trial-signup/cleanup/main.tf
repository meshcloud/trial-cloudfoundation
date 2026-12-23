variable "trial_signup_definition_uuid" {
  type = string
}

resource "meshstack_api_key" "trial_signup_cleanup" {
  metadata = {
    owned_by_workspace = "meshcloud"
  }

  spec = {
    display_name = "Trial Signup Cleanup"
    permissions  = ["BUILDINGBLOCK_LIST", "BUILDINGBLOCK_DELETE"]
  }
}

# Deleting a Trial Signup tears down its workspace building block and meshUser.
resource "meshstack_building_block_definition" "trial_signup_cleanup" {
  metadata = {
    owned_by_workspace = "meshcloud"
    # The "Restrict BuildingBlockDefinitions by Company" policy refuses a definition in meshcloud without it.
    tags = { Company = ["stackit-university"] }
  }

  spec = {
    display_name = "Trial Signup Cleanup"
    description  = "Daily deletes the Trial Signup building blocks whose end date lies more than the grace days back."
    target_type  = "WORKSPACE_LEVEL"

    schedule = {
      mode               = "DRIFT_RECONCILIATION"
      frequency          = "DAILY"
      automatic_approval = true
    }
  }

  version_spec = {
    draft         = true
    deletion_mode = "DELETE"

    implementation = {
      terraform = {
        terraform_version              = "~> 1.12"
        enforce_lock_file              = true
        repository_url                 = "https://github.com/meshcloud/trial-cloudfoundation.git"
        repository_path                = "foundations/meshstack-trial/trial-signup/cleanup/buildingblock"
        ref_name                       = "53809650434fd6507a3186306013e4a9dac65230"
        use_mesh_http_backend_fallback = true
      }
    }

    # No BBD permissions: the run's token would be a second credential next to the key, and the CLI refuses that.
    inputs = {
      trial_signup_definition_uuid = {
        display_name    = "Trial Signup Definition UUID"
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.trial_signup_definition_uuid)
      }
      grace_days = {
        display_name    = "Grace Days"
        description     = "Days after the end date until a Trial Signup is deleted."
        type            = "INTEGER"
        assignment_type = "STATIC"
        argument        = jsonencode(30)
      }
      e2e_grace_days = {
        display_name    = "E2E Grace Days"
        description     = "Grace days of a Trial Signup whose workspace identifier ends with -e2e."
        type            = "INTEGER"
        assignment_type = "STATIC"
        argument        = jsonencode(1)
      }
      MESHSTACK_API_KEY = {
        display_name    = "MESHSTACK_API_KEY"
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(meshstack_api_key.trial_signup_cleanup.status.client_id)
      }
      MESHSTACK_API_SECRET = {
        display_name    = "MESHSTACK_API_SECRET"
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = meshstack_api_key.trial_signup_cleanup.status.client_secret
            secret_version = nonsensitive(sha256(meshstack_api_key.trial_signup_cleanup.status.client_secret))
          }
        }
      }
    }
  }
}

resource "meshstack_building_block" "trial_signup_cleanup" {
  spec = {
    building_block_definition_version_ref = meshstack_building_block_definition.trial_signup_cleanup.version_latest
    display_name                          = "Trial Signup Cleanup"
    target_ref                            = { kind = "meshWorkspace", name = "meshcloud" }
    inputs                                = {}
  }
}

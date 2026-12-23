variable "api_key" {
  type = object({
    client_id     = string
    client_secret = string
  })
  sensitive = true
}

variable "workspace_starterkit_version_uuid" {
  type = string
}

variable "hubspot_access_token" {
  type      = string
  sensitive = true
}

locals {
  hubspot = {
    hubspot_user_id                   = "25035309"
    hubspot_sender_email              = "ckraus@meshcloud.io"
    hubspot_deal_pipeline             = "849073740"  # meshStack Trial
    hubspot_deal_stage                = "1266353785" # Trial Started
    hubspot_onboarding_sequence_id    = "303501154"  # meshStack Trial Sequence
    hubspot_trial_expired_sequence_id = "305699953"
  }
  hubspot_inputs = { for key, value in local.hubspot : key => {
    display_name    = key
    type            = "STRING"
    assignment_type = "STATIC"
    argument        = jsonencode(value)
  } }
}

resource "meshstack_building_block_definition" "trial_signup" {
  metadata = {
    owned_by_workspace = "meshcloud"
    # The "Restrict BuildingBlockDefinitions by Company" policy refuses a definition in meshcloud without it.
    tags = { Company = ["stackit-university"] }
  }

  spec = {
    display_name     = "Trial Signup"
    description      = "A try.meshstack.io trial: the meshUser of the person who signed up and the workspace they get."
    target_type      = "WORKSPACE_LEVEL"
    run_transparency = true
    readme           = file("${path.module}/readme.md")

    # Sends the HubSpot notices and ends the trial, see the readme.
    schedule = {
      mode               = "DRIFT_RECONCILIATION"
      frequency          = "DAILY"
      automatic_approval = true
    }
  }

  version_spec = {
    # Vital: keeps this BBD in draft. A draft BBD is only orderable from its owning workspace
    # (meshcloud), never published to the marketplace. Only the trial signup app orders it.
    draft = true
    # The run deletes its own building block at the end of the trial, which only PURGE allows.
    # A delete in meshPanel therefore leaves workspace building block and meshUser behind.
    deletion_mode = "PURGE"

    implementation = {
      terraform = {
        terraform_version              = "~> 1.12"
        enforce_lock_file              = true
        repository_url                 = "https://github.com/meshcloud/trial-cloudfoundation.git"
        repository_path                = "foundations/meshstack-trial/trial-signup/definition/buildingblock"
        ref_name                       = "25bfb582a1946d117ac34b0421394cb9c36c960d"
        use_mesh_http_backend_fallback = true
      }
    }

    inputs = merge(local.hubspot_inputs, {
      HUBSPOT_ACCESS_TOKEN = {
        display_name    = "HUBSPOT_ACCESS_TOKEN"
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = var.hubspot_access_token
            secret_version = nonsensitive(sha256(var.hubspot_access_token))
          }
        }
      }
      deletion_grace_days = {
        display_name    = "Deletion Grace Days"
        description     = "Days after the end date until the run removes the workspace building block, the meshUser it created and this building block. 1 for e2e signups."
        type            = "INTEGER"
        assignment_type = "STATIC"
        argument        = jsonencode(30)
      }
      MESHSTACK_API_KEY = {
        display_name    = "MESHSTACK_API_KEY"
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(nonsensitive(var.api_key.client_id))
      }
      MESHSTACK_API_SECRET = {
        display_name    = "MESHSTACK_API_SECRET"
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = var.api_key.client_secret
            secret_version = nonsensitive(sha256(var.api_key.client_secret))
          }
        }
      }
      workspace_starterkit_version_uuid = {
        display_name    = "Workspace Starterkit Version"
        type            = "STRING"
        assignment_type = "STATIC"
        argument        = jsonencode(var.workspace_starterkit_version_uuid)
      }

      user = {
        display_name    = "User"
        description     = "The person who signed up. A new meshUser lives as long as this building block; an existing one stays."
        type            = "JSON"
        assignment_type = "USER_INPUT"
        display_order   = 1
        json_schema = jsonencode({
          type                 = "object"
          required             = ["username", "email", "first_name", "last_name", "company_name"]
          additionalProperties = false
          properties = {
            username     = { type = "string", title = "Username", minLength = 1 }
            email        = { type = "string", title = "Email", minLength = 1 }
            first_name   = { type = "string", title = "First Name", minLength = 1 }
            last_name    = { type = "string", title = "Last Name", minLength = 1 }
            company_name = { type = "string", title = "Company Name", minLength = 1 }
            referrer     = { type = "string", title = "Referrer" }
          }
        })
      }
      trial_days = {
        display_name           = "Trial Days"
        description            = "Days from the order until the workspace is destroyed. Raise it to extend the trial."
        type                   = "INTEGER"
        assignment_type        = "USER_INPUT"
        default_value          = jsonencode(30)
        updateable_by_consumer = true
        display_order          = 2
      }
      variant = {
        display_name           = "Variant"
        description            = "trial: platform builder access. stackit-university: Company=stackit-university and a STACKIT sandbox project, which stays after a switch back."
        type                   = "SINGLE_SELECT"
        assignment_type        = "USER_INPUT"
        selectable_values      = ["trial", "stackit-university"]
        default_value          = jsonencode("trial")
        updateable_by_consumer = true
        display_order          = 3
      }
      workspace_identifier_suffix = {
        display_name                   = "Workspace Identifier Suffix"
        description                    = "Appended to the generated workspace identifier, e.g. -e2e for test signups."
        type                           = "STRING"
        assignment_type                = "USER_INPUT"
        is_optional                    = true
        value_validation_regex         = "^-[a-z0-9]{1,8}$"
        validation_regex_error_message = "A dash and up to 8 lowercase letters or digits."
        display_order                  = 4
      }
      adopt_workspace_identifier = {
        display_name    = "Adopt Workspace Identifier"
        description     = "Workspace of a trial from before this building block that was adopted into it. The signup app never sets it."
        type            = "STRING"
        assignment_type = "USER_INPUT"
        is_optional     = true
        display_order   = 5
      }
    })

    outputs = {
      workspace_identifier = {
        display_name    = "Workspace Identifier"
        type            = "STRING"
        assignment_type = "NONE"
      }
      workspace_expiry_date = {
        display_name    = "Workspace Expiry Date"
        type            = "STRING"
        assignment_type = "NONE"
      }
    }
  }
}

output "building_block_definition" {
  value = {
    uuid        = meshstack_building_block_definition.trial_signup.metadata.uuid
    version_ref = meshstack_building_block_definition.trial_signup.version_latest
  }
}

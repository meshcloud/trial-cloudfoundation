variable "stackit_service_account_key" {
  type      = string
  sensitive = true
}

variable "runner_ref" {
  type = object({ kind = string, uuid = string })
}

variable "module_ref" {
  type    = string
  default = "main"
}

locals {
  stackit_org = "05d7eb3f-f875-4bcd-ad0d-a07d62787f21"
}

data "meshstack_workspace" "owner" {
  metadata = {
    name = "meshcloud"
  }
}

# The Hub module stackit/project adds every project user to the org as organization.viewer and
# never removes the role, because a user may be in several projects.
resource "meshstack_building_block_definition" "org_viewer_cleanup" {
  metadata = {
    owned_by_workspace = data.meshstack_workspace.owner.metadata.name
    # The "Restrict BuildingBlockDefinitions by Company" policy refuses a definition in meshcloud without it.
    tags = { Company = ["stackit-university"] }
  }

  spec = {
    display_name = "STACKIT Org Viewer Cleanup"
    description  = "Daily removes organization.viewer from STACKIT org members without any folder or project role."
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
    runner_ref    = var.runner_ref

    implementation = {
      terraform = {
        terraform_version = "~> 1.12"
        # The module has no providers, so there is no lock file to enforce.
        enforce_lock_file              = false
        repository_url                 = "https://github.com/meshcloud/trial-cloudfoundation.git"
        repository_path                = "foundations/meshstack-trial/platforms/stackit/buildingblocks/org-viewer-cleanup/buildingblock"
        ref_name                       = var.module_ref
        use_mesh_http_backend_fallback = true
        # Inlined so that a change to the script ships with the apply of this unit.
        pre_run_script = <<-SH
          set -eu
          [ "$${1:-}" = DESTROY ] && exit 0
          key_file=$(mktemp)
          trap 'rm -f "$key_file"' EXIT
          printf '%s' "$STACKIT_SERVICE_ACCOUNT_KEY" >"$key_file"
          STACKIT_ACCESS_TOKEN=$(stackit auth activate-service-account --service-account-key-path "$key_file" --only-print-access-token)
          export STACKIT_ACCESS_TOKEN
          python3 - <<'PY'
          ${file("${path.module}/cleanup.py")}
          PY
          SH
      }
    }

    inputs = {
      STACKIT_ORGANIZATION_ID = {
        display_name    = "STACKIT Organization ID"
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        argument        = jsonencode(local.stackit_org)
      }
      STACKIT_SERVICE_ACCOUNT_KEY = {
        display_name    = "STACKIT Service Account Key"
        description     = "Key of a service account with the owner role on the org."
        type            = "STRING"
        assignment_type = "STATIC"
        is_environment  = true
        sensitive = {
          argument = {
            secret_value   = var.stackit_service_account_key
            secret_version = nonsensitive(sha256(var.stackit_service_account_key))
          }
        }
      }
    }

    outputs = {
      summary = {
        display_name    = "Summary"
        type            = "STRING"
        assignment_type = "SUMMARY"
      }
    }
  }
}

resource "meshstack_building_block" "org_viewer_cleanup" {
  spec = {
    building_block_definition_version_ref = meshstack_building_block_definition.org_viewer_cleanup.version_latest
    display_name                          = "STACKIT Org Viewer Cleanup"
    target_ref                            = data.meshstack_workspace.owner.ref
    inputs                                = {}
  }
}

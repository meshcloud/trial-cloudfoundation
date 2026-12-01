include "common" {
  path = find_in_parent_folders("common.hcl")
}

dependency "platform" {
  config_path = "../../platform"
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite"
  contents  = <<EOF
provider "meshstack" {
  endpoint  = "https://api.try.meshstack.io"
  workspace = "meshcloud"
}
EOF
}

terraform {
  source = "git::https://github.com/meshcloud/meshstack-hub.git//modules/github/repository?ref=d5bb9aac6cb74c71a82a24cd7c3f231eb0e6b4f2"
}

inputs = {
  meshstack = {
    owning_workspace_identifier = dependency.platform.outputs.owned_by_workspace
  }
  github = {
    org                 = "try-meshstack"
    app_id              = get_env("GITHUB_APP_ID")
    app_installation_id = get_env("GITHUB_APP_INSTALLATION_ID")
    app_pem_file        = get_env("GITHUB_APP_PEM_FILE")
  }
  hub                      = { git_ref = "d5bb9aac6cb74c71a82a24cd7c3f231eb0e6b4f2", bbd_draft = false }
  notification_subscribers = []
}

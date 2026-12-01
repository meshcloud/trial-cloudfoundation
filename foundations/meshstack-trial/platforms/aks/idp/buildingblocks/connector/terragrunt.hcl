include "common" {
  path = find_in_parent_folders("common.hcl")
}

dependency "platform" {
  config_path = "../../platform"
}

dependency "github_repo" {
  config_path = "../github-repo"
}

dependency "connector_backplane" {
  config_path = "./backplane"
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
  source = "git::https://github.com/meshcloud/meshstack-hub.git//modules/aks/github-connector?ref=d5bb9aac6cb74c71a82a24cd7c3f231eb0e6b4f2"
}

inputs = {
  meshstack = {
    owning_workspace_identifier = dependency.platform.outputs.owned_by_workspace
  }
  github = {
    repo_definition_uuid = dependency.github_repo.outputs.building_block_definition.uuid
    org                  = "try-meshstack"
    app_id               = get_env("GITHUB_APP_ID")
    app_installation_id  = get_env("GITHUB_APP_INSTALLATION_ID")
    app_pem_file         = trim(get_env("GITHUB_APP_PEM_FILE"), "\n")
  }
  aks = {
    connector_config_tf_base64 = base64encode(dependency.connector_backplane.outputs.config_tf)
  }
  hub                      = { git_ref = "d5bb9aac6cb74c71a82a24cd7c3f231eb0e6b4f2", bbd_draft = false }
  notification_subscribers = []
}

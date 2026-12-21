include "common" {
  path = find_in_parent_folders("common.hcl")
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite"
  contents  = <<EOF2
# Admin keys and the restricted Company tag need the admin workspace; the objects stay owned by meshcloud.
provider "meshstack" {
  endpoint  = "https://api.try.meshstack.io"
  workspace = "cloudfoundation-admin"
}
EOF2
}

dependency "api_key" {
  config_path = "../api-key"
  mock_outputs = {
    client_id     = "mock-client-id"
    client_secret = "mock-client-secret"
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

dependency "workspace_starterkit" {
  config_path = "../workspace-starterkit"
  mock_outputs = {
    building_block_definition = { version_ref = { uuid = "00000000-0000-0000-0000-000000000000" } }
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

inputs = {
  api_key = {
    client_id     = dependency.api_key.outputs.client_id
    client_secret = dependency.api_key.outputs.client_secret
  }
  workspace_starterkit_version_uuid = dependency.workspace_starterkit.outputs.building_block_definition.version_ref.uuid
}

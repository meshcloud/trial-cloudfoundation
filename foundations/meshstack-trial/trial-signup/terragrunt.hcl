include "common" {
  path = find_in_parent_folders("common.hcl")
}

dependency "workspace_starterkit" {
  config_path = "./workspace-starterkit"
  mock_outputs = {
    building_block_definition = { version_ref = { uuid = "00000000-0000-0000-0000-000000000000" } }
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

inputs = {
  hubspot_access_token              = get_env("HUBSPOT_ACCESS_TOKEN")
  workspace_starterkit_version_uuid = dependency.workspace_starterkit.outputs.building_block_definition.version_ref.uuid
}

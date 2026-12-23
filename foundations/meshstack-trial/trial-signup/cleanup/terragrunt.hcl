include "common" {
  path = find_in_parent_folders("common.hcl")
}

dependency "definition" {
  config_path = "../definition"
  mock_outputs = {
    building_block_definition = { uuid = "00000000-0000-0000-0000-000000000000" }
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

inputs = {
  trial_signup_definition_uuid = dependency.definition.outputs.building_block_definition.uuid
}

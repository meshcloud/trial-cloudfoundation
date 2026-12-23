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
  hubspot = {
    user_id                   = "25035309" # sender of the sequences
    sender_email              = "ckraus@meshcloud.io"
    deal_pipeline             = "849073740"  # meshStack Trial
    deal_stage                = "1266353785" # Trial Started
    onboarding_sequence_id    = "303501154"  # meshStack Trial Sequence
    trial_expired_sequence_id = "305699953"  # Trial Expired Sequence
  }
  hubspot_access_token              = get_env("HUBSPOT_ACCESS_TOKEN")
  workspace_starterkit_version_uuid = dependency.workspace_starterkit.outputs.building_block_definition.version_ref.uuid
}

# Runs of the trial signup building block create the meshUser and order the workspace starterkit
# as its child. A run's own token cannot do either, so the definition passes this key in.
resource "meshstack_api_key" "trial_signup" {
  metadata = {
    owned_by_workspace = "meshcloud"
  }

  spec = {
    display_name = "Trial Signup"
    permissions = [
      "ADM_USER_LIST", "ADM_USER_SAVE", "ADM_USER_DELETE",
      "ADM_BUILDINGBLOCK_LIST", "ADM_BUILDINGBLOCKRUN_LIST", "ADM_BUILDINGBLOCK_SAVE", "ADM_BUILDINGBLOCK_DELETE",
    ]
  }
}

output "client_id" {
  value = meshstack_api_key.trial_signup.status.client_id
}

output "client_secret" {
  value     = meshstack_api_key.trial_signup.status.client_secret
  sensitive = true
}

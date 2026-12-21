include "common" {
  path = find_in_parent_folders("common.hcl")
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite"
  contents  = <<EOF2
# Tag definitions are admin objects, and a login acts with admin rights only in this workspace.
provider "meshstack" {
  endpoint  = "https://api.try.meshstack.io"
  workspace = "cloudfoundation-admin"
}
EOF2
}

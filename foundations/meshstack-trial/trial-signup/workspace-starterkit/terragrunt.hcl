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

include "hub" {
  path   = "./hub.hcl"
  expose = true
}

inputs = {
  hub = {
    git_ref   = include.hub.locals.git_ref
    bbd_draft = include.hub.locals.bbd_draft
  }
}

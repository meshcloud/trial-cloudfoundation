include "common" {
  path = find_in_parent_folders("common.hcl")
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

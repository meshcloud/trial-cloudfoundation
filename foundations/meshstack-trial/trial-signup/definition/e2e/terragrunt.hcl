include "smoke" {
  path   = find_in_parent_folders("smoke.hcl")
  expose = true
}

include "smoke_run" {
  path   = find_in_parent_folders("smoke_run.hcl")
  expose = true
}

terraform {
  source = "."
}

generate "smoke_tfvars" {
  path              = "smoke.auto.tfvars.json"
  if_exists         = "overwrite"
  disable_signature = true
  contents = jsonencode({
    test_context = {
      run_id = include.smoke_run.locals.run_id
    }
  })
}

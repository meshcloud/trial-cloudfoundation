remote_state {
  backend = "gcs"

  generate = {
    path      = "backend.tf"
    if_exists = "overwrite"
  }

  config = {
    bucket = "meshcloud-tf-states"
    # Fixed so that a worktree with another folder name reads the same state.
    prefix = "trial-cloudfoundation/${trimprefix(get_terragrunt_dir(), "${get_repo_root()}/")}"
  }
}

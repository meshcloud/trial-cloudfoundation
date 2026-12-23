# Applied by hand, like the infra/github modules of meshstack-hub, meshstack-cli and terraform-provider-meshstack.
locals {
  github_repository_name = "trial-cloudfoundation"
  github_actions_app_id  = 15368
}

import {
  id = local.github_repository_name
  to = github_repository.this
}

resource "github_repository" "this" {
  name        = local.github_repository_name
  description = "A foundation repository dedicated for shared trials"
  visibility  = "public"

  has_issues   = false
  has_projects = false
  has_wiki     = false

  allow_merge_commit     = false
  allow_squash_merge     = false
  allow_rebase_merge     = true
  allow_update_branch    = true
  delete_branch_on_merge = true

  archive_on_destroy = true

  lifecycle {
    prevent_destroy = true
  }
}

# Maintainers and admins push to main directly, for the commit that pins the building block definitions to a merged PR.
resource "github_repository_ruleset" "protect_default_branch" {
  repository  = github_repository.this.name
  name        = "Protect default branch"
  target      = "branch"
  enforcement = "active"

  bypass_actors {
    actor_id    = 0
    actor_type  = "OrganizationAdmin"
    bypass_mode = "always"
  }

  bypass_actors {
    actor_id    = 5 # admin
    actor_type  = "RepositoryRole"
    bypass_mode = "always"
  }

  bypass_actors {
    actor_id    = 2 # maintain
    actor_type  = "RepositoryRole"
    bypass_mode = "always"
  }

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    commit_message_pattern {
      name     = "Conventional Commits title"
      operator = "regex"
      pattern  = "^(feat|fix|docs|test|ci|chore|refactor|build|perf|revert)(\\([^)]+\\))?!?: .+"
    }

    pull_request {
      required_approving_review_count   = 1
      required_review_thread_resolution = true
      allowed_merge_methods             = ["rebase"]
      dismiss_stale_reviews_on_push     = false
      require_code_owner_review         = false
      require_last_push_approval        = false
    }

    required_status_checks {
      strict_required_status_checks_policy = false

      required_check {
        context        = "pre-commit"
        integration_id = local.github_actions_app_id
      }
    }
  }
}

# A bypass actor skips every rule of a ruleset, so the rules that bind everyone have their own.
resource "github_repository_ruleset" "linear_default_branch" {
  repository  = github_repository.this.name
  name        = "Linear default branch"
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    deletion                = true
    non_fast_forward        = true
    required_linear_history = true
  }
}

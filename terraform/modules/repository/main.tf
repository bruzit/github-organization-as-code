resource "github_repository" "this" {
  name = var.repository.name

  # Metadata
  description  = var.repository.description
  homepage_url = var.repository.homepage_url
  topics       = var.repository.topics

  # Properties
  archive_on_destroy          = true
  allow_auto_merge            = var.repository.visibility == "public" # GitHub Free ignores it on private repositories.
  allow_merge_commit          = false
  allow_rebase_merge          = true
  allow_squash_merge          = true
  allow_update_branch         = true
  squash_merge_commit_title   = "PR_TITLE"
  squash_merge_commit_message = "BLANK"
  delete_branch_on_merge      = true
  has_issues                  = true
  is_template                 = var.repository.is_template
  visibility                  = var.repository.visibility

  # advanced_security omitted: setting it errors on public repositories.
  # Free plan: secret scanning and push protection error on private repositories.
  dynamic "security_and_analysis" {
    for_each = var.repository.visibility == "public" ? [1] : []

    content {
      secret_scanning {
        status = "enabled"
      }
      secret_scanning_push_protection {
        status = "enabled"
      }
    }
  }

  # Contents
  dynamic "template" {
    for_each = var.repository.template == null ? [] : [var.repository.template]

    content {
      owner                = template.value.owner
      repository           = template.value.repository
      include_all_branches = template.value.include_all_branches
    }
  }
}

resource "github_repository_vulnerability_alerts" "this" {
  repository = github_repository.this.name
  enabled    = true
}

locals {
  private_vulnerability_reporting_path = "/repos/${github_repository.this.full_name}/private-vulnerability-reporting"
}

# Not supported by the github provider; available for public repositories only.
resource "restapi_object" "private_vulnerability_reporting" {
  count = var.repository.visibility == "public" ? 1 : 0

  path          = local.private_vulnerability_reporting_path
  read_path     = local.private_vulnerability_reporting_path
  update_path   = local.private_vulnerability_reporting_path
  destroy_path  = local.private_vulnerability_reporting_path
  object_id     = github_repository.this.name
  create_method = "PUT"
  data          = jsonencode({ enabled = true })

  # The provider plans the old ID on a rename, so a new object_id fails the apply.
  lifecycle {
    ignore_changes = [object_id]
  }
}

# github_repository.default_branch is deprecated.
data "github_repository" "this" {
  count = length(var.repository.environments) > 0 ? 1 : 0

  name = github_repository.this.name
}

module "environment" {
  source   = "../environment"
  for_each = var.repository.environments

  repository     = github_repository.this.name
  default_branch = data.github_repository.this[0].default_branch
  environment    = merge(each.value, { name = each.key })
  private        = var.repository.visibility == "private"
}

resource "github_repository_ruleset" "this" {
  for_each = var.repository.rulesets

  repository  = github_repository.this.name
  name        = each.key
  target      = each.value.target == "branch" ? "branch" : "tag"
  enforcement = "active"

  conditions {
    ref_name {
      include = [{ branch = "~DEFAULT_BRANCH", tag = "refs/tags/v*.*.*", major-tag = "refs/tags/v[0-9]*" }[each.value.target]]
      exclude = each.value.target == "major-tag" ? ["refs/tags/v*.*"] : []
    }
  }

  dynamic "bypass_actors" {
    for_each = each.value.bypass_apps

    content {
      actor_id    = bypass_actors.value
      actor_type  = "Integration"
      bypass_mode = "always"
    }
  }

  rules {
    deletion                = true
    update                  = each.value.target != "branch"
    non_fast_forward        = each.value.target == "branch"
    required_linear_history = each.value.target == "branch"

    dynamic "commit_message_pattern" {
      for_each = each.value.target == "branch" ? [1] : []

      content {
        name     = "Conventional commit, lowercase subject"
        operator = "regex"
        pattern  = "^(build|chore|ci|docs|feat|fix|perf|refactor|revert|style|test)(\\([a-z0-9._/-]+\\))?!?: [^A-Z\\n]+(\\n|$)"
      }
    }

    dynamic "pull_request" {
      for_each = each.value.target == "branch" ? [1] : []

      content {
        allowed_merge_methods           = ["rebase", "squash"]
        required_approving_review_count = 0
      }
    }

    dynamic "required_status_checks" {
      for_each = each.value.target == "branch" && length(var.repository.required_checks) > 0 ? [1] : []

      content {
        strict_required_status_checks_policy = true
        do_not_enforce_on_create             = true

        dynamic "required_check" {
          for_each = var.repository.required_checks

          content {
            context        = required_check.value
            integration_id = 15368 # GitHub Actions
          }
        }
      }
    }
  }
}

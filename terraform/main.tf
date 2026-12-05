locals {
  config = try(yamldecode(file(var.config)), {})

  allowed_top_level_keys    = ["organization", "repositories"]
  allowed_organization_keys = ["members", "environments", "rulesets"]
  allowed_members_keys      = ["admins"]
  allowed_repository_keys   = ["name", "description", "homepage_url", "topics", "is_template", "visibility", "template", "environments", "rulesets", "required_checks"]
  allowed_environment_keys  = ["deployment_branches", "variables", "secrets", "reviewers"]
  allowed_ruleset_keys      = ["target", "bypass_apps"]

  organization_admins = try(toset(local.config.organization.members.admins), toset([]))

  organization_environments = try({ for name, environment in local.config.organization.environments : name => environment }, {})
  organization_rulesets     = try({ for name, ruleset in local.config.organization.rulesets : name => ruleset }, {})

  repositories = try({
    for repository in local.config.repositories :
    repository.name => merge(repository, {
      environments = {
        for name, environment in merge(local.organization_environments, try({ for name, environment in repository.environments : name => environment }, {})) :
        name => environment if environment != null
      }
      # GitHub Free: rulesets are unavailable on private repositories.
      rulesets = {
        for name, ruleset in merge(local.organization_rulesets, try({ for name, ruleset in repository.rulesets : name => ruleset }, {})) :
        name => ruleset if ruleset != null && try(repository.visibility, null) != "private"
      }
    })
  }, {})
}

module "repository" {
  source   = "./modules/repository"
  for_each = local.repositories

  repository = each.value
}

resource "github_membership" "admin" {
  for_each = local.organization_admins

  username = each.value
  role     = "admin"

  lifecycle {
    prevent_destroy = true
  }
}

# UI-only setting (integrations/terraform-provider-github#3388); data source outside the check, nested ones show in every plan
data "github_organization" "organization" {
  name = terraform.workspace
}

check "two_factor_requirement" {
  assert {
    condition     = data.github_organization.organization.two_factor_requirement_enabled == true
    error_message = "Organization ${terraform.workspace} does not require two-factor authentication: enable it in Settings / Authentication security."
  }
}

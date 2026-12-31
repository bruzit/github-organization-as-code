mock_provider "github" {
  mock_data "github_organization" {
    defaults = {
      two_factor_requirement_enabled = true
    }
  }
  mock_data "github_repository" {
    defaults = {
      default_branch = "main"
    }
  }
}
mock_provider "restapi" {}

override_resource {
  target = github_membership.admin
}

run "test_yaml" {
  command = apply

  variables {
    config = "../test.yaml"
  }

  assert {
    condition     = keys(github_membership.admin) == ["bruzina"]
    error_message = "Expected admin bruzina."
  }

  assert {
    condition     = keys(module.repository) == [".github", "template", "template-use"]
    error_message = "Expected repositories .github, template, template-use."
  }

  assert {
    condition     = startswith(module.repository[".github"].repository.description, "BruzIT Test organization profile")
    error_message = "Unexpected .github description."
  }

  assert {
    condition     = contains(module.repository[".github"].repository.topics, "terraform") && length(module.repository[".github"].repository.topics) == 10
    error_message = "Unexpected .github topics."
  }

  assert {
    condition     = module.repository["template"].repository.is_template && module.repository["template"].repository.topics == toset(["repository-template"])
    error_message = "Unexpected template is_template or topics."
  }

  assert {
    condition     = module.repository["template-use"].repository.template[0].owner == "bruzit-test" && module.repository["template-use"].repository.template[0].repository == "template" && !module.repository["template-use"].repository.template[0].include_all_branches
    error_message = "Unexpected template-use template."
  }

  assert {
    condition     = alltrue([for m in module.repository : m.repository.archive_on_destroy && m.repository.delete_branch_on_merge])
    error_message = "Every repository must archive on destroy and delete branches on merge."
  }

  assert {
    condition     = keys(module.repository[".github"].environments) == ["autofix", "production", "release", "renovate"] && keys(module.repository["template"].environments) == ["autofix", "release"] && length(module.repository["template-use"].environments) == 0
    error_message = "Expected .github autofix, production, release and renovate, template autofix and release, template-use none."
  }

  assert {
    condition     = length(module.repository[".github"].environments["production"].environment.deployment_branch_policy) == 1 && module.repository[".github"].environments["production"].deployment_policies["~DEFAULT_BRANCH"].branch_pattern == "main"
    error_message = "Unexpected .github production branch policy."
  }

  assert {
    condition     = module.repository[".github"].environments["production"].variables["EXAMPLE"].value == "example" && keys(module.repository[".github"].environments["production"].secrets) == ["EXAMPLE_SECRET"] && module.repository[".github"].environments["release"].variables["GH_SEM_REL_APP_CLIENT_ID"].value == "Iv23ctxCTAnAZtmes2Gv" && keys(module.repository[".github"].environments["release"].secrets) == ["GH_SEM_REL_APP_PEM_FILE"] && module.repository[".github"].environments["autofix"].variables["GH_AUTOFIX_APP_CLIENT_ID"].value == "Iv23lirYh0PXNjka6vzL" && keys(module.repository[".github"].environments["autofix"].secrets) == ["GH_AUTOFIX_APP_PEM_FILE"] && module.repository[".github"].environments["renovate"].variables["GH_RENOVATE_APP_CLIENT_ID"].value == "Iv23linkusGxMg9Cys7P" && keys(module.repository[".github"].environments["renovate"].secrets) == ["GH_RENOVATE_APP_PEM_FILE"]
    error_message = "Expected .github production EXAMPLE, release GH_SEM_REL_APP_CLIENT_ID and GH_SEM_REL_APP_PEM_FILE, autofix GH_AUTOFIX_APP_CLIENT_ID and GH_AUTOFIX_APP_PEM_FILE, renovate GH_RENOVATE_APP_CLIENT_ID and GH_RENOVATE_APP_PEM_FILE."
  }

  assert {
    condition     = module.repository["template"].environments["release"].deployment_policies["~DEFAULT_BRANCH"].branch_pattern == "main"
    error_message = "Unexpected template release branch policy."
  }

  assert {
    condition     = alltrue([for m in module.repository : keys(m.rulesets) == ["default-branch", "major-tags", "release-tags"] && [for a in m.rulesets["default-branch"].bypass_actors : a.actor_id] == [3144447] && m.rulesets["release-tags"].target == "tag" && length(m.rulesets["release-tags"].bypass_actors) == 0 && m.rulesets["major-tags"].conditions[0].ref_name[0].include == tolist(["refs/tags/v[0-9]*"]) && [for a in m.rulesets["major-tags"].bypass_actors : a.actor_id] == [3144447]])
    error_message = "Expected the default-branch ruleset with the semantic-release App bypass, the major-tags ruleset with the same bypass and the release-tags ruleset without bypass in every repository."
  }
}

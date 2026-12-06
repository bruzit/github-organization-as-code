mock_provider "github" {
  mock_data "github_organization" {
    defaults = {
      two_factor_requirement_enabled = true
    }
  }
  mock_data "github_repository" {
    defaults = {
      default_branch = "trunk"
    }
  }
  mock_data "github_user" {
    defaults = {
      id = "1234567"
    }
  }
}
mock_provider "restapi" {}

run "environments" {
  command = apply

  variables {
    config = "tests/fixtures/environments.yaml"
  }

  assert {
    condition     = keys(module.repository["inherit"].environments) == ["release", "staging"]
    error_message = "Expected inherited environments release, staging."
  }

  assert {
    condition     = module.repository["inherit"].environments["release"].deployment_policies["~DEFAULT_BRANCH"].branch_pattern == "trunk" && length(module.repository["inherit"].environments["staging"].deployment_policies) == 0
    error_message = "Unexpected inherited environment settings."
  }

  assert {
    condition     = module.repository["inherit"].environments["release"].variables["APP_ID"].value == "3144447" && keys(module.repository["inherit"].environments["release"].secrets) == ["APP_PEM_FILE"] && length(module.repository["inherit"].environments["staging"].variables) == 0 && length(module.repository["inherit"].environments["staging"].secrets) == 0
    error_message = "Expected organization release variables and secrets inherited."
  }

  assert {
    condition     = length(module.repository["override"].environments["release"].variables) == 0 && length(module.repository["override"].environments["release"].secrets) == 0
    error_message = "A repository environment must replace organization variables and secrets wholesale."
  }

  assert {
    condition     = length(module.repository["override"].environments["release"].deployment_policies) == 0 && length(module.repository["override"].environments["release"].environment.deployment_branch_policy) == 0
    error_message = "A repository environment must replace the organization one wholesale."
  }

  assert {
    condition     = keys(module.repository["opt-out"].environments) == ["staging"]
    error_message = "Expected release opted out."
  }

  assert {
    condition     = keys(module.repository["repository-only"].environments) == ["production", "release", "staging"]
    error_message = "Expected repository-only production next to the organization environments."
  }

  assert {
    condition     = module.repository["repository-only"].environments["production"].environment.environment == "production" && module.repository["repository-only"].environments["production"].environment.repository == "repository-only"
    error_message = "Unexpected repository-only environment."
  }

  assert {
    condition     = module.repository["repository-only"].environments["production"].environment.reviewers[0].users == toset([1234567]) && length(module.repository["inherit"].environments["release"].environment.reviewers) == 0
    error_message = "Expected reviewers on the repository-only environment only."
  }
}

run "private" {
  command = apply

  variables {
    config = "tests/fixtures/environments.yaml"
  }

  assert {
    condition     = keys(module.repository["private"].environments) == ["release", "staging"] && length(module.repository["private"].environments["release"].deployment_policies) == 0 && length(module.repository["private"].environments["release"].environment.deployment_branch_policy) == 0
    error_message = "Private repository environments must have no deployment branch policy."
  }

  assert {
    condition     = module.repository["private"].environments["release"].repository_variables["APP_ID"].value == "3144447" && keys(module.repository["private"].environments["release"].repository_secrets) == ["APP_PEM_FILE"] && length(module.repository["private"].environments["release"].variables) == 0 && length(module.repository["private"].environments["release"].secrets) == 0
    error_message = "Private repository must get organization release variables and secrets at repository level."
  }

  assert {
    condition     = length(module.repository["inherit"].environments["release"].repository_variables) == 0 && length(module.repository["inherit"].environments["release"].repository_secrets) == 0
    error_message = "Public repository must keep environment variables and secrets."
  }
}

run "no_environments" {
  command = plan

  variables {
    config = "tests/fixtures/one-repository.yaml"
  }

  assert {
    condition     = length(module.repository["foo"].environments) == 0
    error_message = "Expected no environments."
  }
}

run "unknown_environment_key" {
  command = plan

  variables {
    config = "tests/fixtures/unknown-environment-key.yaml"
  }

  expect_failures = [var.config]
}

run "unknown_organization_environment_key" {
  command = plan

  variables {
    config = "tests/fixtures/unknown-organization-environment-key.yaml"
  }

  expect_failures = [var.config]
}

run "organization_environment_null" {
  command = plan

  variables {
    config = "tests/fixtures/organization-environment-null.yaml"
  }

  expect_failures = [var.config]
}

run "environments_list" {
  command = plan

  variables {
    config = "tests/fixtures/environments-list.yaml"
  }

  expect_failures = [var.config]
}

run "unknown_organization_key" {
  command = plan

  variables {
    config = "tests/fixtures/unknown-organization-key.yaml"
  }

  expect_failures = [var.config]
}

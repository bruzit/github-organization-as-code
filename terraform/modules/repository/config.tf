terraform {
  required_version = "~> 1.15"

  required_providers {
    github = {
      source = "integrations/github"
    }
    restapi = {
      source  = "Mastercard/restapi"
      version = "~> 3.0"
    }
  }
}

mock_provider "github" {}
mock_provider "restapi" {}

run "create" {
  command = apply

  variables {
    repository = {
      name       = "foo"
      visibility = "public"
    }
  }
}

run "rename" {
  command = plan

  variables {
    repository = {
      name       = "bar"
      visibility = "public"
    }
  }

  assert {
    condition     = restapi_object.private_vulnerability_reporting[0].object_id == "foo"
    error_message = "Rename must keep the object ID."
  }
}

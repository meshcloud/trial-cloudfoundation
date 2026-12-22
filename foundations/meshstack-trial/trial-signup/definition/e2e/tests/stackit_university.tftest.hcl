variables {
  case_suffix = "u"
}

run "stackit_university" {
  variables {
    variant = "stackit-university"
  }

  assert {
    condition     = output.signup.succeeded
    error_message = "stackit-university signup did not succeed: ${output.signup.health_status}."
  }

  assert {
    condition     = output.workspace_block.project_identifier == "stackit-university"
    error_message = "Expected the STACKIT project, got '${output.workspace_block.project_identifier}'."
  }

  assert {
    condition     = !output.workspace_block.options.platform_builder_access && output.workspace_block.options.tags["Company"] == ["stackit-university"]
    error_message = "Unexpected workspace options for stackit-university: ${jsonencode(output.workspace_block.options)}."
  }
}

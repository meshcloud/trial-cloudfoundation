# One signup switches trial -> stackit-university -> trial, as platform engineers do on the parent.
# The workspace stays, and the STACKIT project stays after the switch back.

variables {
  case_suffix = "s"
}

run "trial" {
  variables {
    variant = "trial"
  }

  assert {
    condition     = output.signup.succeeded
    error_message = "Trial signup did not succeed: ${output.signup.health_status}."
  }

  assert {
    condition     = can(regex("^e2e-[0-9a-f]{8}-e2e$", output.signup.workspace_identifier))
    error_message = "Unexpected workspace identifier ${output.signup.workspace_identifier}."
  }

  assert {
    condition     = output.workspace_block.project_identifier == ""
    error_message = "A trial got project ${output.workspace_block.project_identifier}."
  }

  assert {
    condition     = output.workspace_block.options.platform_builder_access && !contains(keys(output.workspace_block.options.tags), "Company")
    error_message = "Unexpected workspace options for a trial: ${jsonencode(output.workspace_block.options)}."
  }

  assert {
    condition     = output.workspace_block.options.tags["Referrer"] == ["e2e"] && output.workspace_block.options.destroy_contents
    error_message = "Referrer tag or destroy_contents missing: ${jsonencode(output.workspace_block.options)}."
  }

  assert {
    condition     = contains(output.expected_expiry_dates, output.signup.workspace_expiry_date)
    error_message = "Expected expiry date in ${jsonencode(output.expected_expiry_dates)}, got ${output.signup.workspace_expiry_date}."
  }
}

run "stackit_university" {
  variables {
    variant                       = "stackit-university"
    previous_workspace_identifier = run.trial.signup.workspace_identifier
  }

  assert {
    condition     = output.signup.succeeded
    error_message = "Switch to stackit-university did not succeed: ${output.signup.health_status}."
  }

  assert {
    condition     = output.signup.workspace_identifier == var.previous_workspace_identifier
    error_message = "The switch changed the workspace identifier."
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

run "trial_again" {
  variables {
    variant                       = "trial"
    trial_days                    = 2
    previous_workspace_identifier = run.stackit_university.signup.workspace_identifier
  }

  assert {
    condition     = output.signup.succeeded
    error_message = "Switch back to trial did not succeed: ${output.signup.health_status}."
  }

  assert {
    condition     = output.signup.workspace_identifier == var.previous_workspace_identifier
    error_message = "The switch back changed the workspace identifier."
  }

  assert {
    condition     = output.workspace_block.project_identifier == "stackit-university"
    error_message = "The STACKIT project did not stay after the switch back."
  }

  assert {
    condition     = output.workspace_block.options.platform_builder_access && !contains(keys(output.workspace_block.options.tags), "Company")
    error_message = "Unexpected workspace options after the switch back: ${jsonencode(output.workspace_block.options)}."
  }

  assert {
    condition     = contains(output.expected_expiry_dates, output.signup.workspace_expiry_date)
    error_message = "Raising trial_days did not move the expiry date to ${jsonencode(output.expected_expiry_dates)}: ${output.signup.workspace_expiry_date}."
  }
}

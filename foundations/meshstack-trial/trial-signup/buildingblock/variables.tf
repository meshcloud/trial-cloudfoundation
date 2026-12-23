variable "user" {
  type = object({
    username     = string
    email        = string
    first_name   = string
    last_name    = string
    company_name = string
    referrer     = optional(string)
  })
  nullable = false
}

variable "trial_days" {
  type     = number
  nullable = false
}

variable "variant" {
  type     = string
  nullable = false

  validation {
    condition     = contains(["trial", "stackit-university"], var.variant)
    error_message = "variant must be trial or stackit-university."
  }
}

variable "workspace_identifier_suffix" {
  type     = string
  nullable = false
  default  = ""
}

variable "workspace_starterkit_version_uuid" {
  type     = string
  nullable = false
}

variable "adopt_workspace_identifier" {
  type        = string
  default     = null
  description = "Workspace of a trial that the signup app created before this building block existed and that was adopted into it. Only such building blocks carry it."
}

variable "hubspot" {
  type = object({
    user_id                   = string
    sender_email              = string
    deal_pipeline             = string
    deal_stage                = string
    onboarding_sequence_id    = string
    trial_expired_sequence_id = string
  })
  nullable = false
}

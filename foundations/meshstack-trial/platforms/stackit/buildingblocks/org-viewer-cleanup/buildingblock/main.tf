terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

variable "organization_id" {
  type = string
}

# A provisioner runs only on apply, so a dry run removes nothing.
resource "terraform_data" "cleanup" {
  triggers_replace = timestamp()

  provisioner "local-exec" {
    command     = "python3 -u cleanup.py"
    working_dir = path.module
    environment = { STACKIT_ORGANIZATION_ID = var.organization_id }
  }
}

# Read after the script ran: a data source that depends on a changed resource waits for the apply.
data "local_file" "summary" {
  filename   = "${path.module}/summary.md"
  depends_on = [terraform_data.cleanup]
}

output "summary" {
  value = data.local_file.summary.content
}

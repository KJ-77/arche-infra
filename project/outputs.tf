# The one file to fill in for a new project. Every other folder reads it, so nothing is written down twice.
# (Only the state bucket's name is repeated, in each backend.tf: Terraform reads those before anything else.)

output "name" {
  description = "Starts the name of everything, databases included. Lowercase letters and digits only."
  value       = "arche"
}

output "region" {
  value = "eu-central-1"
}

output "account_id" {
  description = "The project's AWS account. Terraform refuses to touch any other."
  value       = "000000000000" # TODO(launch): the client's account number
}

output "alerts_email" {
  description = "Who hears about unexpected costs."
  value       = "alerts@example.com" # TODO(launch): a mailbox somebody reads
}

output "api_repository" {
  description = "The repo that may deploy. GitHub puts the ids in its proof, so a reused name gets nobody in."
  value = {
    owner    = "KJ-77"
    owner_id = 75828949
    name     = "arche-api"
    id       = 1507835738
  }
}

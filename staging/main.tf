# Where every change on main goes first. Only you use it.

module "project" {
  source = "../project"
}

provider "aws" {
  region              = module.project.region
  allowed_account_ids = [module.project.account_id]

  default_tags {
    tags = { project = module.project.name, folder = "staging" }
  }
}

module "environment" {
  source = "../modules/environment"

  project     = module.project
  environment = "staging"
  workflow    = "staging.yml"
  web_origins = ["http://localhost:5180", "https://staging.example.com"] # TODO(launch): the web app's staging address

  app_connections = 5 # few on purpose, so a runaway query here can't starve production

  # Test users only, so nothing is lost with them.
  protected = false
}

output "environment" {
  description = "What the web app and the workflow need to know."
  value       = module.environment
}

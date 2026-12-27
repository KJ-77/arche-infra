# What the client's customers use. It only changes when somebody presses Release.

module "project" {
  source = "../project"
}

provider "aws" {
  region              = module.project.region
  allowed_account_ids = [module.project.account_id]

  default_tags {
    tags = { project = module.project.name, folder = "production" }
  }
}

module "environment" {
  source = "../modules/environment"

  project     = module.project
  environment = "production"
  workflow    = "release.yml"
  web_origins = ["https://app.example.com"] # TODO(launch): the web app's real address

  app_connections = 40 # half of what the server can take
}

output "environment" {
  description = "What the web app and the workflow need to know."
  value       = module.environment
}

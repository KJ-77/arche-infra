# This folder creates the bucket its own state goes into. So the first apply keeps the state on your machine.
# Then uncomment this and run `terraform init -migrate-state`.

# terraform {
#   backend "s3" {
#     bucket       = "arche-terraform-000000000000"
#     key          = "_bootstrap/terraform.tfstate"
#     region       = "eu-central-1"
#     use_lockfile = true
#   }
# }

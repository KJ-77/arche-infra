terraform {
  backend "s3" {
    bucket       = "arche-terraform-000000000000"
    key          = "production/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
  }
}

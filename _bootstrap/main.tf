# Once per AWS account: what has to exist before anything else can.

module "project" {
  source = "../project"
}

provider "aws" {
  region              = module.project.region
  allowed_account_ids = [module.project.account_id]

  default_tags {
    tags = { project = module.project.name, folder = "_bootstrap" }
  }
}

# ---- Terraform's state ----------------------------------------------------------------------------

# Encrypted with AWS's own key. A key of our own would cost a dollar a month and add nothing here: whoever
# can read this bucket could use the key too.
#trivy:ignore:AWS-0132
resource "aws_s3_bucket" "state" {
  bucket = "${module.project.name}-terraform-${module.project.account_id}"

  # Without its state, Terraform no longer knows what it built.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "state" {
  bucket     = aws_s3_bucket.state.id
  depends_on = [aws_s3_bucket_public_access_block.state]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "OnlyEncryptedConnections"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket     = aws_s3_bucket.state.id
  depends_on = [aws_s3_bucket_versioning.state]

  rule {
    id     = "old-versions"
    status = "Enabled"
    filter {}

    # The last ten stay however old they are, to go back to.
    noncurrent_version_expiration {
      noncurrent_days           = 90
      newer_noncurrent_versions = 10
    }
  }
}

# ---- GitHub ---------------------------------------------------------------------------------------

# Lets workflows prove who they are, so no AWS key is ever stored in GitHub. By itself it allows nothing:
# each environment has a role that says which workflow may do what.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# ---- Limits ---------------------------------------------------------------------------------------

resource "aws_budgets_budget" "monthly" {
  name         = "${module.project.name}-monthly"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = "25" # both environments come to about 17
  limit_unit   = "USD"

  notification {
    notification_type          = "FORECASTED"
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    subscriber_email_addresses = [module.project.alerts_email]
  }

  notification {
    notification_type          = "ACTUAL"
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    subscriber_email_addresses = [module.project.alerts_email]
  }
}

# A new account may run only a handful of functions at once. This asks AWS for the normal number, which is
# free and can take a day or two.
resource "aws_servicequotas_service_quota" "functions_at_once" {
  service_code = "lambda"
  quota_code   = "L-B99A9384"
  value        = 1000
}

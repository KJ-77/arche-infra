# Who the users are. Each environment has its own, so a test account never exists in production.
#
# Signing in with an email address can't be changed later: Cognito would need a new pool, and everybody would
# have to sign up again.

resource "aws_cognito_user_pool" "this" {
  name                = local.name
  user_pool_tier      = "ESSENTIALS" # free up to 10,000 users a month
  deletion_protection = var.protected ? "ACTIVE" : "INACTIVE"

  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]

  username_configuration {
    case_sensitive = false
  }

  # Long rather than complicated, as NIST advises.
  password_policy {
    minimum_length                   = 12
    require_lowercase                = false
    require_numbers                  = false
    require_symbols                  = false
    require_uppercase                = false
    temporary_password_validity_days = 7
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  # A new address has to be confirmed before it replaces the old one.
  user_attribute_update_settings {
    attributes_require_verification_before_update = ["email"]
  }
}

# The web app. It has no secret, because nothing in a browser stays secret.
resource "aws_cognito_user_pool_client" "web" {
  name         = "web"
  user_pool_id = aws_cognito_user_pool.this.id

  explicit_auth_flows           = ["ALLOW_USER_SRP_AUTH", "ALLOW_REFRESH_TOKEN_AUTH"]
  prevent_user_existence_errors = "ENABLED"
  enable_token_revocation       = true

  access_token_validity  = 1
  id_token_validity      = 1
  refresh_token_validity = 30

  token_validity_units {
    access_token  = "hours"
    id_token      = "hours"
    refresh_token = "days"
  }
}

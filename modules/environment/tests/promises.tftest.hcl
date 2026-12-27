# What this module promises, checked without an AWS account: the provider is a stand-in that makes up ids.

mock_provider "aws" {
  override_during = plan

  mock_data "aws_db_instance" {
    defaults = { address = "arche.internal", port = 5432, master_username = "arche_master" }
  }
  mock_data "aws_subnets" {
    defaults = { ids = ["subnet-a", "subnet-b"] }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111122223333:role/example" }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = { arn = "arn:aws:logs:eu-central-1:111122223333:log-group:example" }
  }
}

variables {
  environment     = "staging"
  workflow        = "staging.yml"
  web_origins     = ["https://staging.example.com"]
  app_connections = 5

  project = {
    name       = "arche"
    region     = "eu-central-1"
    account_id = "111122223333"
    api_repository = {
      owner    = "KJ-77"
      owner_id = 75828949
      name     = "arche-api"
      id       = 1507835738
    }
  }
}

run "the_api_can_read_its_own_password_and_no_other" {
  command = plan

  assert {
    condition = jsonencode([
      for rule in jsondecode(aws_iam_role_policy.function["api"].policy).Statement : rule
      if strcontains(jsonencode(rule.Action), "ssm:")
      ]) == jsonencode([{
        Effect   = "Allow"
        Action   = "ssm:GetParameter"
        Resource = ["arn:aws:ssm:eu-central-1:111122223333:parameter/arche/staging/database/app-password"]
    }])
    error_message = "The api function may read something other than its own password."
  }
}

run "the_migrator_never_reaches_another_environment" {
  command = plan

  assert {
    condition = alltrue(flatten([
      for rule in jsondecode(aws_iam_role_policy.function["migrator"].policy).Statement : [
        for arn in rule.Resource : anytrue([
          startswith(arn, "arn:aws:ssm:eu-central-1:111122223333:parameter/arche/staging/"),
          arn == "arn:aws:ssm:eu-central-1:111122223333:parameter/arche/shared/database/master-password",
        ])
      ] if strcontains(jsonencode(rule.Action), "ssm:")
    ]))
    error_message = "The migrator may read or write passwords that aren't this environment's."
  }
}

run "only_one_workflow_on_main_can_deploy" {
  command = plan

  assert {
    condition = jsondecode(aws_iam_role.deploy.assume_role_policy).Statement[0].Condition == {
      StringEquals = {
        "token.actions.githubusercontent.com:aud"              = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub"              = "repo:KJ-77@75828949/arche-api@1507835738:ref:refs/heads/main"
        "token.actions.githubusercontent.com:job_workflow_ref" = "KJ-77/arche-api/.github/workflows/staging.yml@refs/heads/main"
      }
    }
    error_message = "Something other than the staging workflow on main could sign in."
  }

  assert {
    condition = alltrue([
      for rule in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      alltrue([for arn in rule.Resource : startswith(arn, "arn:aws:lambda:eu-central-1:111122223333:function:arche-staging-")])
      && alltrue([for action in rule.Action : can(regex("^lambda:(Get|Invoke|Publish|Update)[A-Za-z]+$", action))])
    ])
    error_message = "The deploy role may do more than ship code to this environment's functions."
  }
}

run "everything_under_v1_needs_a_token" {
  command = plan

  assert {
    condition     = [for key, route in aws_apigatewayv2_route.this : key if route.authorization_type == "NONE"] == ["GET /health", "OPTIONS /v1/{proxy+}"]
    error_message = "A route is open that shouldn't be."
  }
}

# The names in the API's README ("When it's deployed"). A missing one only shows up on the first deploy.
run "the_functions_get_the_settings_they_start_with" {
  command = plan

  assert {
    condition = length(setsubtract(
      ["PROJECT", "ENVIRONMENT", "DATABASE_HOST", "DATABASE_PORT", "AWS_USE_DUALSTACK_ENDPOINT", "NODE_EXTRA_CA_CERTS"],
      keys(aws_lambda_function.this["api"].environment[0].variables),
    )) == 0
    error_message = "The api function is missing a setting."
  }

  assert {
    condition = length(setsubtract(
      ["DATABASE_MASTER_USER", "APP_CONNECTIONS"],
      keys(aws_lambda_function.this["migrator"].environment[0].variables),
    )) == 0
    error_message = "The migrator is missing a setting."
  }
}

run "a_star_is_not_a_web_address" {
  command = plan

  variables {
    web_origins = ["*"]
  }

  expect_failures = [var.web_origins]
}

run "a_repo_that_was_never_filled_in_is_refused" {
  command = plan

  variables {
    project = {
      name           = "arche"
      region         = "eu-central-1"
      account_id     = "111122223333"
      api_repository = { owner = "KJ-77", owner_id = 75828949, name = "arche-api", id = 0 }
    }
  }

  expect_failures = [var.project]
}

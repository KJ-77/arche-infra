# What GitHub may do here: ship code to the two functions and call them. No AWS key is stored anywhere.
# GitHub signs a statement of which workflow is asking, and AWS compares it with the conditions below.
#
# Whoever can change that workflow or the code on main can still run code here, with what the functions may
# do. That's why main is protected.

locals {
  repository = var.project.api_repository
}

resource "aws_iam_role" "deploy" {
  name = "${local.name}-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = "arn:aws:iam::${var.project.account_id}:oidc-provider/token.actions.githubusercontent.com" }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"

          # This repo, on main. The ids are part of it, so somebody who takes over the name still can't get in.
          "token.actions.githubusercontent.com:sub" = join("", [
            "repo:${local.repository.owner}@${local.repository.owner_id}",
            "/${local.repository.name}@${local.repository.id}:ref:refs/heads/main",
          ])

          # And only this one workflow in it.
          "token.actions.githubusercontent.com:job_workflow_ref" = join("", [
            "${local.repository.owner}/${local.repository.name}",
            "/.github/workflows/${var.workflow}@refs/heads/main",
          ])
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "deploy" {
  name = "ship-code"
  role = aws_iam_role.deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "lambda:GetAlias",
        "lambda:GetFunction",
        "lambda:GetFunctionConfiguration",
        "lambda:InvokeFunction",
        "lambda:PublishVersion",
        "lambda:UpdateAlias",
        "lambda:UpdateFunctionCode",
      ]
      Resource = flatten([for key in keys(local.functions) : [
        "arn:aws:lambda:${local.account}:function:${local.name}-${key}",
        "arn:aws:lambda:${local.account}:function:${local.name}-${key}:*",
      ]])
    }]
  })
}

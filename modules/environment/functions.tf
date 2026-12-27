# Terraform makes the functions and their settings. Releases bring the code. So an apply never undoes a
# release, and a changed setting goes live with the next one.

resource "aws_lambda_function" "this" {
  for_each   = local.functions
  depends_on = [aws_iam_role_policy.function]

  function_name = "${local.name}-${each.key}"
  role          = aws_iam_role.function[each.key].arn
  runtime       = "nodejs24.x"
  architectures = ["arm64"]
  handler       = "index.handler"
  memory_size   = each.value.memory
  timeout       = each.value.timeout
  filename      = data.archive_file.placeholder.output_path
  publish       = true

  vpc_config {
    subnet_ids                  = data.aws_subnets.private.ids
    security_group_ids          = [data.aws_security_group.functions.id]
    ipv6_allowed_for_dual_stack = true
  }

  environment {
    variables = merge({
      PROJECT       = var.project.name
      ENVIRONMENT   = var.environment
      DATABASE_HOST = data.aws_db_instance.this.address
      DATABASE_PORT = data.aws_db_instance.this.port

      # The network's only way out is IPv6, so AWS has to be called on the addresses that have it.
      AWS_USE_DUALSTACK_ENDPOINT = "true"
      NODE_OPTIONS               = "--dns-result-order=ipv6first --enable-source-maps"

      # Amazon's own certificates, already on Lambda. Without them the database can't prove who it is, and
      # the app refuses to sign in.
      NODE_EXTRA_CA_CERTS = "/var/runtime/ca-cert.pem"
    }, each.value.variables)
  }

  logging_config {
    log_format = "Text" # the app already writes JSON
    log_group  = aws_cloudwatch_log_group.function[each.key].name
  }

  lifecycle {
    ignore_changes = [filename]
  }
}

# The gateway calls this name, never a version. A release points it at the new version and notes down the one
# before, so going back takes a second.
resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = aws_lambda_function.this["api"].function_name
  function_version = aws_lambda_function.this["api"].version

  lifecycle {
    ignore_changes = [description, function_version]
  }
}

# Stands in until the first release.
data "archive_file" "placeholder" {
  type        = "zip"
  output_path = "${path.module}/.placeholder.zip"

  source {
    filename = "index.mjs"
    content  = "export const handler = async () => ({ statusCode: 503, body: 'Nothing has been released here yet.' });"
  }
}

resource "aws_cloudwatch_log_group" "function" {
  for_each = local.functions

  name              = "/aws/lambda/${local.name}-${each.key}"
  retention_in_days = 30
}

# ---- What each function may do --------------------------------------------------------------------

resource "aws_iam_role" "function" {
  for_each = local.functions

  name = "${local.name}-${each.key}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "function" {
  for_each = local.functions

  name = "what-it-needs"
  role = aws_iam_role.function[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [for rule in each.value.secrets : merge({ Effect = "Allow" }, rule)],
      [
        {
          Effect   = "Allow"
          Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
          Resource = ["arn:aws:logs:${local.account}:log-group:/aws/lambda/${local.name}-${each.key}:*"]
        },
        # Lambda needs these to connect the function to the private network.
        {
          Effect   = "Allow"
          Action   = local.network_actions
          Resource = ["*"]
        },
        # The function's own code doesn't, and AWS advises taking them away from it.
        {
          Effect   = "Deny"
          Action   = concat(local.network_actions, ["ec2:DetachNetworkInterface"])
          Resource = ["*"]
          Condition = {
            ArnEquals = { "lambda:SourceFunctionArn" = "arn:aws:lambda:${local.account}:function:${local.name}-${each.key}" }
          }
        },
      ],
    )
  })
}

locals {
  network_actions = [
    "ec2:AssignPrivateIpAddresses",
    "ec2:CreateNetworkInterface",
    "ec2:DeleteNetworkInterface",
    "ec2:DescribeNetworkInterfaces",
    "ec2:DescribeSubnets",
    "ec2:UnassignPrivateIpAddresses",
  ]
}

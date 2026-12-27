output "api_url" {
  value = aws_apigatewayv2_api.this.api_endpoint
}

output "deploy_role" {
  description = "What the workflow signs in as."
  value       = aws_iam_role.deploy.arn
}

output "user_pool_id" {
  value = aws_cognito_user_pool.this.id
}

output "web_client_id" {
  value = aws_cognito_user_pool_client.web.id
}

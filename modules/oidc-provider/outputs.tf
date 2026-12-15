output "arn" {
  description = "ARN of the GitHub Actions OIDC provider. Pass it to the root module as oidc_provider_arn."
  value       = aws_iam_openid_connect_provider.github_actions.arn
}

output "url" {
  description = "Issuer URL of the OIDC provider."
  value       = aws_iam_openid_connect_provider.github_actions.url
}

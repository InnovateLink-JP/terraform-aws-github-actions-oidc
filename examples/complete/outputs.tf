output "role_arn" {
  description = "Set it as role-to-assume of aws-actions/configure-aws-credentials."
  value       = module.github_actions_role.arn
}

output "ssm_parameter_names" {
  description = "Full names of the parameters the role can read."
  value       = module.github_actions_role.ssm_parameter_names
}

output "arn" {
  description = "ARN of the IAM role. Pass it as role-to-assume of aws-actions/configure-aws-credentials."
  value       = aws_iam_role.this.arn
}

output "name" {
  description = "Name of the IAM role."
  value       = aws_iam_role.this.name
}

output "ssm_parameter_names" {
  description = "Full names of the Parameter Store parameters the role can read. Empty when ssm_parameters is null."
  value       = tolist(local.ssm_parameter_names)
}

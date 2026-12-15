variable "aws_region" {
  description = "AWS region of the Parameter Store parameters."
  type        = string
  default     = "ap-northeast-1"
}

variable "role_name" {
  description = "Name of the IAM role."
  type        = string
}

variable "github_owner" {
  description = "Owner of the GitHub repository."
  type        = string
}

variable "github_owner_id" {
  description = "Numeric ID of the owner of the GitHub repository."
  type        = string
}

variable "github_repository" {
  description = "Name of the GitHub repository, without the owner."
  type        = string
}

variable "github_repository_id" {
  description = "Numeric ID of the GitHub repository."
  type        = string
}

variable "subject_claims" {
  description = "Parts of the OIDC sub claim after the repository part."
  type        = list(string)
  default     = ["ref:refs/heads/main"]
}

variable "parameter_path" {
  description = "Parameter Store path the role may read under."
  type        = string
}

variable "parameter_names" {
  description = "Names of the parameters under parameter_path that the role may read."
  type        = set(string)
}

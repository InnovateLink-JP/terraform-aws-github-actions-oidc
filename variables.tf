variable "name" {
  description = "Name of the IAM role. Make it unique within the AWS account."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.name))
    error_message = "name must be a valid IAM role name of 1-64 characters."
  }
}

variable "description" {
  description = "Description of the IAM role. When null, a description naming the trusted repository is used."
  type        = string
  default     = null
}

variable "oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC provider (the arn output of modules/oidc-provider)."
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:iam::[0-9]{12}:oidc-provider/token\\.actions\\.githubusercontent\\.com$", var.oidc_provider_arn))
    error_message = "oidc_provider_arn must be the ARN of the token.actions.githubusercontent.com OIDC provider."
  }
}

variable "github_owner" {
  description = "Owner (organization or user) of the repository whose workflow runs may assume the role."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?$", var.github_owner))
    error_message = "github_owner must be a GitHub user or organization name."
  }
}

variable "github_owner_id" {
  description = "Numeric ID of github_owner. The trust policy requires it in repository_owner_id, so a different owner that reuses the name cannot assume the role."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.github_owner_id))
    error_message = "github_owner_id must be the numeric ID of the owner."
  }
}

variable "github_repository" {
  description = "Name of the repository whose workflow runs may assume the role, without the owner."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]{1,100}$", var.github_repository))
    error_message = "github_repository must be a repository name without the owner."
  }
}

variable "github_repository_id" {
  description = "Numeric ID of github_repository. The trust policy requires it in repository_id, so a different repository that reuses the name cannot assume the role."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.github_repository_id))
    error_message = "github_repository_id must be the numeric ID of the repository."
  }
}

variable "subject_claims" {
  description = "Parts of the OIDC sub claim after the repository part. Only runs whose sub exactly matches one of them, in either the name form or the name-and-ID form, may assume the role."
  type        = list(string)

  validation {
    condition = length(var.subject_claims) > 0 && alltrue([
      for claim in var.subject_claims :
      can(regex("^(?:pull_request|ref:refs/heads/[A-Za-z0-9._/-]+|ref:refs/tags/[A-Za-z0-9._/-]+|environment:[A-Za-z0-9._-]+)$", claim))
    ])
    error_message = "subject_claims must list one or more of pull_request, ref:refs/heads/<branch>, ref:refs/tags/<tag>, and environment:<name>. Wildcards are not allowed."
  }
}

variable "ssm_parameters" {
  description = "Parameter Store parameters the role may read. Grants ssm:GetParameters and kms:Decrypt via SSM for the names under path only. When null, nothing is granted."
  type = object({
    path  = string
    names = set(string)
  })
  default = null

  validation {
    condition = var.ssm_parameters == null ? true : (
      can(regex("^/[A-Za-z0-9._-]+(?:/[A-Za-z0-9._-]+)*$", var.ssm_parameters.path))
      && length(var.ssm_parameters.names) > 0
      && alltrue([for name in var.ssm_parameters.names : can(regex("^[A-Z][A-Z0-9_]*$", name))])
    )
    error_message = "ssm_parameters.path must look like /<app>/<environment>, and ssm_parameters.names must list one or more upper-case environment variable names."
  }
}

variable "managed_policy_arns" {
  description = "ARNs of managed policies to attach. Keys are names of your choice."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for arn in values(var.managed_policy_arns) : can(regex("^arn:[^:]+:iam::(?:[0-9]{12}|aws):policy/.+$", arn))])
    error_message = "Values of managed_policy_arns must be IAM policy ARNs."
  }
}

variable "inline_policies" {
  description = "Inline policies to attach. Keys are policy names and values are policy JSON documents."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for name in keys(var.inline_policies) : can(regex("^[A-Za-z0-9+=,.@_-]{1,128}$", name)) && name != "read-ssm-parameters"])
    error_message = "Keys of inline_policies must be valid IAM policy names. read-ssm-parameters is reserved."
  }
}

variable "path" {
  description = "Path of the IAM role."
  type        = string
  default     = "/"
  nullable    = false

  validation {
    condition     = can(regex("^(?:/|/[!-~]{1,510}/)$", var.path))
    error_message = "path must be / or begin and end with / (at most 512 characters)."
  }
}

variable "permissions_boundary_arn" {
  description = "ARN of the managed policy to set as the permissions boundary of the role. When null, no boundary is set."
  type        = string
  default     = null

  validation {
    condition     = var.permissions_boundary_arn == null ? true : can(regex("^arn:[^:]+:iam::(?:[0-9]{12}|aws):policy/.+$", var.permissions_boundary_arn))
    error_message = "permissions_boundary_arn must be an IAM policy ARN."
  }
}

variable "max_session_duration" {
  description = "Maximum session duration of the temporary credentials, in seconds."
  type        = number
  default     = 3600

  validation {
    condition     = var.max_session_duration >= 3600 && var.max_session_duration <= 43200
    error_message = "max_session_duration must be between 3600 and 43200."
  }
}

variable "tags" {
  description = "Tags applied to the IAM role."
  type        = map(string)
  default     = {}
  nullable    = false
}

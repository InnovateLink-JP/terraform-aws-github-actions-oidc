data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

locals {
  issuer_host_path = "token.actions.githubusercontent.com"
  repository       = "${var.github_owner}/${var.github_repository}"

  subjects = flatten([
    for claim in var.subject_claims : [
      "repo:${local.repository}:${claim}",
      "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repository}@${var.github_repository_id}:${claim}",
    ]
  ])

  ssm_parameter_names = var.ssm_parameters == null ? [] : [
    for name in sort(tolist(var.ssm_parameters.names)) : "${var.ssm_parameters.path}/${name}"
  ]
  ssm_parameter_arns = [
    for name in local.ssm_parameter_names :
    "arn:${data.aws_partition.current.partition}:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter${name}"
  ]
}

data "aws_iam_policy_document" "trust" {
  statement {
    sid     = "AssumeFromGitHubActions"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.issuer_host_path}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.issuer_host_path}:sub"
      values   = local.subjects
    }

    condition {
      test     = "StringEquals"
      variable = "${local.issuer_host_path}:repository_owner_id"
      values   = [var.github_owner_id]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.issuer_host_path}:repository_id"
      values   = [var.github_repository_id]
    }
  }
}

resource "aws_iam_role" "this" {
  name                 = var.name
  path                 = var.path
  permissions_boundary = var.permissions_boundary_arn
  description          = coalesce(var.description, "Assumed by GitHub Actions runs of ${local.repository}.")
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  max_session_duration = var.max_session_duration
  tags                 = var.tags
}

data "aws_iam_policy_document" "ssm_read" {
  count = var.ssm_parameters == null ? 0 : 1

  statement {
    sid       = "ReadParameters"
    actions   = ["ssm:GetParameters"]
    resources = local.ssm_parameter_arns
  }

  statement {
    sid       = "DecryptViaSsmOnly"
    actions   = ["kms:Decrypt"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["ssm.${data.aws_region.current.region}.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:PARAMETER_ARN"
      values   = local.ssm_parameter_arns
    }
  }
}

resource "aws_iam_role_policy" "ssm_read" {
  count = var.ssm_parameters == null ? 0 : 1

  name   = "read-ssm-parameters"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.ssm_read[0].json
}

resource "aws_iam_role_policy" "inline" {
  for_each = var.inline_policies

  name   = each.key
  role   = aws_iam_role.this.id
  policy = each.value
}

resource "aws_iam_role_policy_attachment" "managed" {
  for_each = var.managed_policy_arns

  role       = aws_iam_role.this.name
  policy_arn = each.value
}

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "ap-northeast-1"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  name                 = "example-github-actions"
  oidc_provider_arn    = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
  github_owner         = "example-org"
  github_owner_id      = "1000"
  github_repository    = "example-app"
  github_repository_id = "2000"
  subject_claims       = ["pull_request", "ref:refs/heads/main"]
}

run "trust_policy_matches_only_the_listed_subjects" {
  command = plan

  assert {
    condition     = aws_iam_role.this.name == "example-github-actions"
    error_message = "The role name must be name."
  }

  assert {
    condition     = aws_iam_role.this.description == "Assumed by GitHub Actions runs of example-org/example-app."
    error_message = "The default description must name the trusted repository."
  }

  assert {
    condition     = aws_iam_role.this.path == "/" && aws_iam_role.this.permissions_boundary == null
    error_message = "The role must have path / and no permissions boundary by default."
  }

  assert {
    condition     = data.aws_iam_policy_document.trust.statement[0].actions == toset(["sts:AssumeRoleWithWebIdentity"])
    error_message = "Only sts:AssumeRoleWithWebIdentity may be allowed."
  }

  assert {
    condition     = one(data.aws_iam_policy_document.trust.statement[0].principals).identifiers == toset([var.oidc_provider_arn])
    error_message = "Only the GitHub Actions OIDC provider may be trusted."
  }

  assert {
    condition = toset([for condition in data.aws_iam_policy_document.trust.statement[0].condition : "${condition.test} ${condition.variable} ${join(",", condition.values)}"]) == toset([
      "StringEquals token.actions.githubusercontent.com:aud sts.amazonaws.com",
      "StringEquals token.actions.githubusercontent.com:repository_owner_id 1000",
      "StringEquals token.actions.githubusercontent.com:repository_id 2000",
      "StringEquals token.actions.githubusercontent.com:sub repo:example-org/example-app:pull_request,repo:example-org@1000/example-app@2000:pull_request,repo:example-org/example-app:ref:refs/heads/main,repo:example-org@1000/example-app@2000:ref:refs/heads/main",
    ])
    error_message = "aud, the repository IDs and sub (name form and name-and-ID form) must match exactly with StringEquals."
  }

  assert {
    condition     = length(aws_iam_role_policy.ssm_read) == 0 && length(aws_iam_role_policy.inline) == 0 && length(aws_iam_role_policy_attachment.managed) == 0
    error_message = "No permission is granted by default."
  }

  assert {
    condition     = length(output.ssm_parameter_names) == 0
    error_message = "ssm_parameter_names must be empty without ssm_parameters."
  }
}

run "ssm_parameters_grant_only_the_listed_names" {
  command = plan

  variables {
    ssm_parameters = {
      path  = "/example-app/test"
      names = ["TEST_USER_PASSWORD", "TEST_USER_EMAIL"]
    }
  }

  assert {
    condition     = output.ssm_parameter_names == tolist(["/example-app/test/TEST_USER_EMAIL", "/example-app/test/TEST_USER_PASSWORD"])
    error_message = "ssm_parameter_names must be path joined with the sorted names."
  }

  assert {
    condition     = data.aws_iam_policy_document.ssm_read[0].statement[0].actions == toset(["ssm:GetParameters"])
    error_message = "Only ssm:GetParameters may be allowed (not GetParametersByPath)."
  }

  assert {
    condition = data.aws_iam_policy_document.ssm_read[0].statement[0].resources == toset([
      "arn:aws:ssm:ap-northeast-1:123456789012:parameter/example-app/test/TEST_USER_EMAIL",
      "arn:aws:ssm:ap-northeast-1:123456789012:parameter/example-app/test/TEST_USER_PASSWORD",
    ])
    error_message = "Only the listed parameters may be read."
  }

  assert {
    condition = toset([for condition in data.aws_iam_policy_document.ssm_read[0].statement[1].condition : "${condition.test} ${condition.variable} ${join(",", condition.values)}"]) == toset([
      "StringEquals kms:ViaService ssm.ap-northeast-1.amazonaws.com",
      "StringEquals kms:EncryptionContext:PARAMETER_ARN arn:aws:ssm:ap-northeast-1:123456789012:parameter/example-app/test/TEST_USER_EMAIL,arn:aws:ssm:ap-northeast-1:123456789012:parameter/example-app/test/TEST_USER_PASSWORD",
    ])
    error_message = "kms:Decrypt must be limited to SSM and the listed parameters."
  }

  assert {
    condition     = aws_iam_role_policy.ssm_read[0].name == "read-ssm-parameters"
    error_message = "The SSM read permission must be the inline policy read-ssm-parameters."
  }
}

run "github_owner_and_description_are_used" {
  command = plan

  variables {
    github_owner = "another-owner"
    description  = "Deploys example-app."
  }

  assert {
    condition     = contains([for condition in data.aws_iam_policy_document.trust.statement[0].condition : join(",", condition.values)], "repo:another-owner/example-app:pull_request,repo:another-owner@1000/example-app@2000:pull_request,repo:another-owner/example-app:ref:refs/heads/main,repo:another-owner@1000/example-app@2000:ref:refs/heads/main")
    error_message = "The owner in sub must follow github_owner."
  }

  assert {
    condition     = aws_iam_role.this.description == "Deploys example-app."
    error_message = "description must be used when given."
  }
}

run "path_and_permissions_boundary_are_set" {
  command = plan

  variables {
    path                     = "/ci/"
    permissions_boundary_arn = "arn:aws:iam::123456789012:policy/ci-boundary"
  }

  assert {
    condition     = aws_iam_role.this.path == "/ci/" && aws_iam_role.this.permissions_boundary == "arn:aws:iam::123456789012:policy/ci-boundary"
    error_message = "path and permissions_boundary_arn must be applied to the role."
  }
}

run "attaches_managed_and_inline_policies" {
  command = plan

  variables {
    managed_policy_arns = {
      readonly = "arn:aws:iam::aws:policy/ReadOnlyAccess"
    }
    inline_policies = {
      deploy = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  assert {
    condition     = aws_iam_role_policy_attachment.managed["readonly"].policy_arn == "arn:aws:iam::aws:policy/ReadOnlyAccess"
    error_message = "managed_policy_arns must be attached."
  }

  assert {
    condition     = aws_iam_role_policy.inline["deploy"].name == "deploy"
    error_message = "inline_policies must be attached under their key."
  }
}

run "rejects_wildcards_and_invalid_inputs" {
  command = plan

  variables {
    oidc_provider_arn        = "arn:aws:iam::123456789012:oidc-provider/oidc.vercel.com/example"
    github_owner             = "-invalid"
    github_owner_id          = "abc"
    github_repository        = "owner/repository"
    github_repository_id     = "1a"
    path                     = "ci"
    permissions_boundary_arn = "not-an-arn"
    subject_claims           = ["ref:refs/heads/*"]
    ssm_parameters = {
      path  = "relative/path"
      names = ["lowercase"]
    }
    inline_policies = {
      read-ssm-parameters = "{}"
    }
    max_session_duration = 60
  }

  expect_failures = [
    var.oidc_provider_arn,
    var.github_owner,
    var.github_owner_id,
    var.github_repository,
    var.github_repository_id,
    var.path,
    var.permissions_boundary_arn,
    var.subject_claims,
    var.ssm_parameters,
    var.inline_policies,
    var.max_session_duration,
  ]
}

run "rejects_an_empty_subject_list" {
  command = plan

  variables {
    subject_claims = []
  }

  expect_failures = [var.subject_claims]
}

run "oidc_provider_trusts_github_actions_for_sts" {
  command = plan

  module {
    source = "./modules/oidc-provider"
  }

  variables {
    tags = {
      Environment = "ci"
    }
  }

  assert {
    condition     = aws_iam_openid_connect_provider.github_actions.url == "https://token.actions.githubusercontent.com"
    error_message = "The issuer must be token.actions.githubusercontent.com."
  }

  assert {
    condition     = aws_iam_openid_connect_provider.github_actions.client_id_list == toset(["sts.amazonaws.com"])
    error_message = "The only audience must be sts.amazonaws.com."
  }

  assert {
    condition     = output.url == "https://token.actions.githubusercontent.com"
    error_message = "url must be the issuer URL."
  }

  assert {
    condition     = aws_iam_openid_connect_provider.github_actions.tags == tomap({ Environment = "ci" })
    error_message = "tags must be applied to the OIDC provider."
  }
}

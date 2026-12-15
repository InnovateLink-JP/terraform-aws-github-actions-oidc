module "oidc_provider" {
  source = "../../modules/oidc-provider"
}

module "github_actions_role" {
  source = "../.."

  name                 = var.role_name
  oidc_provider_arn    = module.oidc_provider.arn
  github_owner         = var.github_owner
  github_owner_id      = var.github_owner_id
  github_repository    = var.github_repository
  github_repository_id = var.github_repository_id
  subject_claims       = var.subject_claims

  ssm_parameters = {
    path  = var.parameter_path
    names = var.parameter_names
  }
}

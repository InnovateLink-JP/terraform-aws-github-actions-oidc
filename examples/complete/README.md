# examples/complete

GitHub Actions の OIDC provider と、Parameter Store の値を読むロール 1 つを作る例です。state はこのディレクトリのローカルに置きます（backend の設定はありません）。

| 手順 | 作業 |
| --- | --- |
| 1 | `terraform.tfvars.example` を `terraform.tfvars` にコピーし、下の表に従って値を書き換える |
| 2 | `terraform init` |
| 3 | `terraform plan` で作るものを確かめ、`terraform apply` |
| 4 | `terraform output role_arn` の値をワークフローの `role-to-assume` に書く（[ルートの README](../../README.md#2-ワークフロー) の手順 2） |

| 変数 | 例 | 内容 |
| --- | --- | --- |
| `aws_region` | `ap-northeast-1` | parameter を置く region |
| `role_name` | `acme-shop-github-deploy` | ロールの名前 |
| `github_owner` | `your-github-owner` | リポジトリの所有者（Organization か個人アカウント） |
| `github_owner_id` | `123456` | 所有者の数値 ID（`gh api repos/<owner>/<repo> --jq '.owner.id'`） |
| `github_repository` | `your-repository` | リポジトリの名前（所有者を含まない） |
| `github_repository_id` | `1296269` | リポジトリの数値 ID（`gh api repos/<owner>/<repo> --jq '.id'`） |
| `subject_claims` | `["ref:refs/heads/main"]` | ロールを引き受けられる実行。`main` ブランチの push などの実行だけ |
| `parameter_path` | `/shop/ci` | 読ませる parameter のパス |
| `parameter_names` | `["DEPLOY_TOKEN"]` | `parameter_path` の下で読ませる名前 |

GitHub Actions の OIDC provider がアカウントにすでにある場合は、`main.tf` の `module "oidc_provider"` を消し、その ARN を `oidc_provider_arn` に直接渡します。

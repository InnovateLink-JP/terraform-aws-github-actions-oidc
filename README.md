# terraform-aws-github-actions-oidc

GitHub Actions のワークフローが、長期のアクセスキーなしで AWS を使うための Terraform module です。GitHub Actions の OIDC トークンでロールを引き受けます。引き受けられる実行（リポジトリと、ブランチ・タグ・PR・environment）を、名前と不変の ID の完全一致で絞り、権限は入力で選んで付けます。

「GitHub」は GitHub, Inc. の、「AWS」は Amazon Web Services の製品名です。このリポジトリは GitHub・AWS の公式のものではありません。

## 構成

```mermaid
flowchart LR
    subgraph GH["GitHub Actions"]
        WF["ワークフローの実行<br/>repo:&lt;owner&gt;/&lt;repository&gt;:&lt;claim&gt;<br/>repository_owner_id・repository_id"]
    end
    subgraph AWS["AWS account"]
        subgraph M1["modules/oidc-provider（account に 1 つ）"]
            OIDC["IAM OIDC provider<br/>token.actions.githubusercontent.com"]
        end
        subgraph M2["ルートの module（ロールごと）"]
            ROLE["IAM role"]
            POL["ssm_parameters<br/>managed_policy_arns<br/>inline_policies"]
        end
    end
    WF -->|OIDC token| OIDC
    OIDC -->|"AssumeRoleWithWebIdentity<br/>aud・sub・各 ID が完全一致"| ROLE
    POL -.->|attach| ROLE
```

| パス | 単位 | 作るもの |
| --- | --- | --- |
| [`modules/oidc-provider`](modules/oidc-provider) | AWS アカウントに 1 つ | IAM OIDC provider |
| ルート（このディレクトリ） | ロールごと | IAM role と、その信頼ポリシー・権限 |
| [`examples/complete`](examples/complete) | - | 上の 2 つを使う Terraform の例。そのまま `terraform apply` できる |

## 前提

| 必要なもの | 条件 |
| --- | --- |
| Terraform | 1.11 以上。AWS provider 6.x |
| AWS の権限 | IAM の OIDC provider・role・role policy を作れること |
| GitHub | ロールを引き受けるリポジトリの所有者と名前、それぞれの数値 ID。ワークフローに `permissions: id-token: write` |

## 使い方

### 1. Terraform

```hcl
module "github_oidc" {
  source = "git::https://github.com/InnovateLink-JP/terraform-aws-github-actions-oidc.git//modules/oidc-provider?ref=v1.0.0"
}

module "deploy_role" {
  source = "git::https://github.com/InnovateLink-JP/terraform-aws-github-actions-oidc.git?ref=v1.0.0"

  name                 = "acme-shop-github-deploy"
  oidc_provider_arn    = module.github_oidc.arn
  github_owner         = "your-github-owner"
  github_owner_id      = "123456"
  github_repository    = "your-repository"
  github_repository_id = "1296269"
  subject_claims       = ["ref:refs/heads/main"]

  ssm_parameters = {
    path  = "/shop/ci"
    names = ["DEPLOY_TOKEN"]
  }
}

output "role_arn" {
  value = module.deploy_role.arn
}
```

この例では、`your-github-owner/your-repository` の `main` ブランチの実行だけがロール `acme-shop-github-deploy` を引き受け、`/shop/ci/DEPLOY_TOKEN` だけを読めます。

数値 ID は `gh api repos/<owner>/<repo> --jq '.owner.id, .id'` で調べます（1 行目が所有者、2 行目がリポジトリ）。

`subject_claims` には、ロールを引き受けさせたい実行を書きます。

| 引き受けさせたい実行 | `subject_claims` に書く値 |
| --- | --- |
| `main` ブランチでの実行（push など） | `ref:refs/heads/main` |
| タグ `v1.2.3` での実行 | `ref:refs/tags/v1.2.3`（ワイルドカードは書けない）。リリースタグ（`v*`）で動かすときは、`environment:` を使い、その environment のデプロイ対象をタグで制限する |
| PR での実行（`pull_request` イベント） | `pull_request` |
| environment `production` を指定したジョブ | `environment:production`。environment を指定したジョブは、ブランチに関係なくこの形になり、`ref:` の値とは一致しない |

GitHub Actions の OIDC provider がアカウントにすでにある場合は、`modules/oidc-provider` を使わず、その ARN を `oidc_provider_arn` に渡します。

### 2. ワークフロー

```yaml
permissions:
  id-token: write
  contents: read

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: aws-actions/configure-aws-credentials@<commit SHA>
        with:
          role-to-assume: <output role_arn の値>
          aws-region: ap-northeast-1
      - run: aws ssm get-parameters --names /shop/ci/DEPLOY_TOKEN --with-decryption --query "Parameters[].Name"
```

`subject_claims` に書いた実行と一致しないジョブ（別のブランチ、別のリポジトリなど）は、`AssumeRoleWithWebIdentity` で拒否されます。`pull_request` イベントの fork からの PR は、GitHub が `id-token` を発行しないため、この module の条件に届く前に止まります（private リポジトリで fork の PR に書き込みトークンを渡す設定にしている場合を除く）。`pull_request_target` と `workflow_run` は base リポジトリの ref で動くため、PR のコードを checkout して実行するワークフローには `id-token: write` を付けません。

## 入力と出力

### ルートの module

| 入力 | 既定値 | 内容 |
| --- | --- | --- |
| `name` | なし（必須） | ロールの名前。アカウント内で一意にする |
| `oidc_provider_arn` | なし（必須） | `token.actions.githubusercontent.com` の OIDC provider の ARN（`modules/oidc-provider` の `arn`） |
| `github_owner` | なし（必須） | リポジトリの所有者（Organization か個人アカウント） |
| `github_owner_id` | なし（必須） | 所有者の数値 ID。`repository_owner_id` の条件になる |
| `github_repository` | なし（必須） | リポジトリの名前（所有者を含まない） |
| `github_repository_id` | なし（必須） | リポジトリの数値 ID。`repository_id` の条件になる |
| `subject_claims` | なし（必須） | OIDC の `sub` のうちリポジトリの部分より後ろ。`pull_request`・`ref:refs/heads/<ブランチ>`・`ref:refs/tags/<タグ>`・`environment:<名前>` を 1 つ以上。`<ブランチ>`・`<タグ>` に使える文字は英数字と `.`・`_`・`/`・`-`、`<名前>` は英数字と `.`・`_`・`-` |
| `description` | `null` | ロールの説明。`null` なら引き受けるリポジトリを書いた説明 |
| `ssm_parameters` | `null` | `{ path, names }`。`path` の下の `names` だけを読める権限を付ける |
| `managed_policy_arns` | `{}` | 付ける管理ポリシーの ARN。キーは利用者が付ける名前 |
| `inline_policies` | `{}` | 付けるインラインポリシー。キーはポリシー名、値は JSON（`read-ssm-parameters` は使えない） |
| `max_session_duration` | `3600` | 一時認証情報の最長の有効時間（秒、3600〜43200） |
| `path` | `"/"` | ロールの path |
| `permissions_boundary_arn` | `null` | ロールに設定する permissions boundary の管理ポリシーの ARN。`null` なら設定しない |
| `tags` | `{}` | ロールに付けるタグ |

| 出力 | 内容 |
| --- | --- |
| `arn` | ロールの ARN。`aws-actions/configure-aws-credentials` の `role-to-assume` に渡す |
| `name` | ロールの名前 |
| `ssm_parameter_names` | ロールが読める parameter の完全な名前。`ssm_parameters` が `null` なら空 |

### modules/oidc-provider

| 入力 | 既定値 | 内容 |
| --- | --- | --- |
| `tags` | `{}` | OIDC provider に付けるタグ |

| 出力 | 内容 |
| --- | --- |
| `arn` | OIDC provider の ARN。ルートの module の `oidc_provider_arn` に渡す |
| `url` | 発行者の URL |

## 仕様

| 対象 | 項目 | 仕様 |
| --- | --- | --- |
| OIDC provider | issuer | `https://token.actions.githubusercontent.com` |
| OIDC provider | audience | `sts.amazonaws.com`（`aws-actions/configure-aws-credentials` の既定値） |
| role | trust policy | `sts:AssumeRoleWithWebIdentity` を OIDC provider だけに許可する |
| role | 条件 | すべて `StringEquals`。`aud` が `sts.amazonaws.com`、`repository_owner_id` が `github_owner_id`、`repository_id` が `github_repository_id`、`sub` が `subject_claims` それぞれの 2 つの形（`repo:<owner>/<repo>:<claim>`、`repo:<owner>@<owner_id>/<repo>@<repo_id>:<claim>`）のどれか。ワイルドカードは書けない |
| role policy | `ssm_parameters` | インラインポリシー `read-ssm-parameters`。列挙した parameter への `ssm:GetParameters` と、`kms:ViaService` が `ssm.<region>.amazonaws.com` で `kms:EncryptionContext:PARAMETER_ARN` が列挙した parameter のときだけの `kms:Decrypt`。`ssm:GetParameter`（単数）と `GetParametersByPath` は付けない。parameter の ARN と `ssm.<region>` は provider のリージョンで作る |
| role policy | `managed_policy_arns`・`inline_policies` | 書いたとおりに付ける |

## 制約

| 制約 | 内容 |
| --- | --- |
| OIDC provider の数 | 同じ発行者の OIDC provider は AWS アカウントに 1 つだけ作れる。すでにある場合は既存の ARN を使う |
| `sub` の 2 つの形 | 2026-07-15 より後に作成（または改名・移管）したリポジトリの `sub` は `repo:<owner>@<owner_id>/<repo>@<repo_id>:...` の形で、それより前に作成して切り替えていないリポジトリは `repo:<owner>/<repo>:...` の形。どちらでも使えるよう両方の形を許す。ID は別の条件キーでも固定するので、片方の形を足しても対象のリポジトリは変わらない |
| `environment:` の前提 | `environment:<名前>` は、ワークフローを編集できる人なら誰でも指定できる。environment の Deployment branches and tags で、デプロイできるブランチ・タグを制限する。private リポジトリでは GitHub Pro・Team 以上が必要 |
| `ref:` の前提 | `ref:refs/heads/<ブランチ>` は、そのブランチを ref として動くすべてのイベント（`workflow_dispatch`・`pull_request_target`・`workflow_run` など。`schedule` と `pull_request_target` は既定ブランチ）に一致する。そのブランチにワークフローを push できる人を、ブランチ保護で絞る。タグも同様に、タグの保護で作成できる人を絞る |
| `pull_request` の信頼 | `pull_request` を `subject_claims` に書くと、PR のコード（テスト・依存・スクリプト）が role の権限を使える。その role にはテスト専用の値や読み取りだけを付ける |
| `sub` の形 | `sub` の形を変える設定（リポジトリの OIDC の subject のカスタマイズ）をしていない前提。変えている場合は一致しない |
| 発行者 | GitHub.com の発行者だけ。GitHub Enterprise Server などの別の発行者は扱わない |
| リポジトリの改名・移管・再作成 | 改名・移管・削除して作り直したあとは、ロールが引き受けを拒否する。変数（名前と ID）を更新して apply するまで続く。古い名前を別のリポジトリが取得しても、`repository_id` が一致せず拒否される |
| `subject_claims` の数 | 1 件につき `sub` が 2 つ（名前の形と、名前と ID の形）できる。件数は IAM の信頼ポリシーのサイズ上限（既定 2,048 文字）で決まる |
| 暗号化 | SecureString を前提にする。カスタマー管理キーを使う場合は、キーポリシーで IAM policy による許可を有効にする |

## 検証

| 試験 | 方法 | 結果 |
| --- | --- | --- |
| Terraform の構成 | リポジトリのルートで `terraform init` → `terraform test`（mock provider を使い、AWS には接続しない） | `0 failed` |
| 例の構成 | `examples/complete` で `terraform init -backend=false` → `terraform validate` | `Success! The configuration is valid.` |
| 引き受けの制限 | 構築後に、`subject_claims` に書いていないブランチのワークフローから `role-to-assume` で引き受ける | `AssumeRoleWithWebIdentity` が `AccessDenied` で失敗する |

## 撤去

ワークフローが `role-to-assume` を使わない状態に戻してから、作成と逆の順に削除します。

1. ワークフローから `aws-actions/configure-aws-credentials` の手順を消す。
2. ルートの module を削除する。role と role policy が消え、parameter は残る。
3. `modules/oidc-provider` は、同じアカウントのほかの role がそれを信頼していないことを確かめてから削除する。

## Issue と PR

Issue と PR は受け付けますが、対応するかどうかと時期は約束しません。脆弱性は [SECURITY.md](SECURITY.md) の方法で報告してください。

## ライセンス

[Apache License 2.0](LICENSE)

## 参照

- [GitHub: Configuring OpenID Connect in Amazon Web Services](https://docs.github.com/en/actions/security-for-github-actions/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- [GitHub: OpenID Connect reference（subject claim の形）](https://docs.github.com/en/actions/reference/security/oidc)
- [aws-actions/configure-aws-credentials](https://github.com/aws-actions/configure-aws-credentials)
- [IAM の OIDC ID プロバイダ](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_create_oidc.html)
- [How AWS Systems Manager Parameter Store uses AWS KMS](https://docs.aws.amazon.com/kms/latest/developerguide/services-parameter-store.html)

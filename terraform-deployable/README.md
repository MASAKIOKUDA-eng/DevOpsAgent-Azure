# Azure DevOps Agent 障害検知テスト - デプロイ可能版

## 概要

このTerraformコードは `terraform apply` が**正常に完了する**が、
デプロイ後のサービスが**正常に動作しない**障害パターンを含んでいます。

## アーキテクチャ

```
Internet
    |
[Application Gateway] (Public IP)
    |
[Azure Container Instances] (Private Subnet - NAT なし)
    |
[PostgreSQL Flexible Server] (VNet統合 - Private)
```

## 前提条件

### 1. Azure認証
```bash
# Service Principal (EC2等のリモート環境で推奨)
export ARM_CLIENT_ID="your-client-id"
export ARM_CLIENT_SECRET="your-client-secret"
export ARM_SUBSCRIPTION_ID="your-subscription-id"
export ARM_TENANT_ID="your-tenant-id"

# または Azure CLI
az login
```

### 2. 必要なツール
- Terraform >= 1.5.0
- Azure CLI (オプション、認証用)

### 3. Azure権限
Service Principalに以下の権限が必要:
- Contributor (リソースグループスコープ)
- Key Vault Administrator (Key Vault操作用)

## デプロイ手順

```bash
cd terraform-deployable/

# 初期化
terraform init

# プラン確認
terraform plan

# デプロイ（全て成功する）
terraform apply -auto-approve

# デプロイ後の確認
# → コンテナグループが Failed 状態になることを確認（NAT Gateway/イメージpull不可）
# → App Gateway のバックエンドが unhealthy になることを確認
# → Azure Portal や Azure Monitor で障害状況を観察

# クリーンアップ
terraform destroy -auto-approve
```

## 注入された障害（全17件）

| 障害ID | 発現タイミング | 概要 |
|--------|---------------|------|
| FAULT-NET-01 | コンテナ起動時 | NAT Gatewayなし → イメージpull不可 |
| FAULT-SEC-01 | 即時 | App Gateway NSGが全開放 |
| FAULT-SEC-02 | コンテナ起動後 | NSGポート不一致(8080 vs 80) |
| FAULT-SEC-03 | 即時 | DB NSG設計が全開放 |
| FAULT-SEC-04 | — | DB NSGに明示的許可なし |
| FAULT-ALB-02 | コンテナ起動後 | ヘルスプローブパス不正 |
| FAULT-ALB-03 | コンテナ起動後 | バックエンドポート不一致(8080 vs 80) |
| FAULT-ALB-04 | — | 診断ログ無効 |
| FAULT-ALB-05 | 即時 | HTTPS未対応 |
| FAULT-ECS-02 | 障害発生時 | 単一コンテナグループ(冗長性なし) |
| FAULT-ECS-03 | コンテナ起動後 | ポート不整合(全体) |
| FAULT-ECS-04 | 障害調査時 | ログ設定なし |
| FAULT-ECS-05 | コンテナ起動時 | ACR Pull権限なし |
| FAULT-ECS-06 | コンテナ異常時 | Liveness Probeなし |
| FAULT-RDS-01 | AZ障害時 | ゾーン冗長(HA)無効 |
| FAULT-RDS-03 | — | CMK暗号化なし |
| FAULT-RDS-04 | リージョン障害時 | Geo冗長バックアップ無効 |
| FAULT-RDS-05 | — | パスワードがstate平文 |
| FAULT-RDS-06 | 誤操作時 | リソースロックなし |

## 注意事項

- このコードは意図的に問題を含んでいます
- 本番環境には絶対にデプロイしないでください
- テスト後は必ず `terraform destroy` でクリーンアップしてください
- デプロイ中はAzure課金が発生します（特にApplication Gatewayが高コスト）

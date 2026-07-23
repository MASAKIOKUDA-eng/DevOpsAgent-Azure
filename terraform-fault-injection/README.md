# Azure DevOps Agent 障害検知テスト用 Terraform コード

## 概要

このTerraformコードは、Azure DevOps Agentの障害検知能力を検証するために、
シンプルなWebサービス構成（Application Gateway + Azure Container Instances + PostgreSQL Flexible Server）に**意図的な障害**を注入したものです。

## アーキテクチャ

```
Internet
    |
[Application Gateway]
    |
[Azure Container Instances]
    |
[Azure Database for PostgreSQL Flexible Server]
```

## 注入された障害カテゴリ

| カテゴリ | 障害数 | 説明 |
|---------|--------|------|
| ネットワーク | 3 | NSG設定ミス、ルーティング不備 |
| 可用性 | 3 | 単一ゾーン、レプリカなし |
| パフォーマンス | 2 | リソース不足、スケーリング不備 |
| セキュリティ | 4 | パブリック公開、暗号化なし |
| 設定 | 3 | ヘルスプローブ不備、ポート不一致 |

## ファイル構成

```
terraform-fault-injection/
├── README.md                 # このファイル
├── FAULT_CATALOG.md          # 障害一覧と期待される検知結果
├── main.tf                   # プロバイダー設定・リソースグループ
├── variables.tf              # 変数定義
├── outputs.tf                # 出力定義
├── vnet.tf                   # VNet・ネットワーク構成
├── nsg.tf                    # ネットワークセキュリティグループ
├── appgw.tf                  # Application Gateway
├── container.tf              # Azure Container Instances
└── database.tf               # Azure Database for PostgreSQL
```

## AWSとの対応関係

| AWS リソース | Azure リソース | ファイル |
|-------------|---------------|---------|
| VPC | Virtual Network (VNet) | vnet.tf |
| Security Groups | Network Security Groups (NSG) | nsg.tf |
| Application Load Balancer | Application Gateway | appgw.tf |
| ECS Fargate | Azure Container Instances (ACI) | container.tf |
| RDS PostgreSQL | Azure Database for PostgreSQL Flexible Server | database.tf |

## 使い方

このコードは**実際にデプロイするものではありません**。
DevOps Agentに静的解析させ、障害を検知できるかを確認するためのテストケースです。

```bash
# DevOps Agentに解析させる例
devops-agent analyze ./terraform-fault-injection/
```

## 注意事項

- ⚠️ このコードは意図的に問題を含んでいます
- ⚠️ 本番環境には絶対にデプロイしないでください
- ⚠️ 学習・テスト目的でのみ使用してください

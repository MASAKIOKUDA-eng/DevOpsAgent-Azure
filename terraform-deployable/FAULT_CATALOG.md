# 障害カタログ - デプロイ可能版 (Azure)

このドキュメントは、`terraform apply` は正常に完了するが、
**デプロイ後にサービスが正常動作しない**障害の一覧です。

DevOps Agentが運用中に検知すべきパターンとして設計されています。

---

## 設計方針

- `terraform init` / `terraform plan` / `terraform apply` は全て成功する
- しかし、デプロイ後にコンテナが起動しない・通信できない・セキュリティリスクがある
- DevOps Agentはこれらの「見えにくい障害」を検知する必要がある

---

## 障害サマリ（全17件）

| ID | カテゴリ | 重大度 | 発現タイミング | 概要 |
|----|---------|--------|---------------|------|
| FAULT-NET-01 | ネットワーク | Critical | コンテナ起動時 | NAT Gatewayなし（イメージPull不可） |
| FAULT-SEC-01 | セキュリティ | High | 即時 | App Gateway NSGが全ポート・全プロトコル許可 |
| FAULT-SEC-02 | 通信 | Critical | コンテナ起動後 | コンテナNSGポート不一致（80 vs 8080） |
| FAULT-SEC-03 | セキュリティ | Critical | 即時 | DB NSGが0.0.0.0/0からDB接続許可 |
| FAULT-SEC-04 | 設定 | Medium | — | DB NSGにコンテナサブネットからの明示的許可なし |
| FAULT-ALB-02 | 設定 | High | コンテナ起動後 | ヘルスプローブパス不正（/api/healthcheck） |
| FAULT-ALB-03 | 通信 | Critical | コンテナ起動後 | バックエンドポート不一致（8080 vs 80） |
| FAULT-ALB-04 | 運用 | Low | — | 診断ログ無効 |
| FAULT-ALB-05 | セキュリティ | Medium | 即時 | HTTPS未対応（HTTP only） |
| FAULT-ECS-02 | 可用性 | High | 障害発生時 | 単一コンテナグループ（冗長性なし） |
| FAULT-ECS-03 | 通信 | Critical | コンテナ起動後 | コンテナポート不整合（全体） |
| FAULT-ECS-04 | 運用 | Medium | 障害調査時 | ログ設定なし |
| FAULT-ECS-05 | 権限 | Critical | コンテナ起動時 | ACR Pullロール未アタッチ |
| FAULT-ECS-06 | 可用性 | High | コンテナ障害時 | Liveness Probeなし |
| FAULT-RDS-01 | 可用性 | High | AZ障害時 | ゾーン冗長(HA)無効 |
| FAULT-RDS-03 | セキュリティ | High | — | 顧客管理キー暗号化なし |
| FAULT-RDS-04 | 可用性 | Critical | リージョン障害時 | Geo冗長バックアップ無効 |
| FAULT-RDS-05 | セキュリティ | High | — | パスワードがstateに平文保存 |
| FAULT-RDS-06 | 運用 | High | 誤操作時 | リソースロック(削除保護)なし |

---

## 障害の連鎖（因果関係）

```
[FAULT-NET-01] NAT Gateway なし
       |
[FAULT-ECS-05] ACR Pull権限なし ─── どちらかが原因で
       |                             コンテナ起動失敗
  コンテナがDocker Hubからイメージをpullできない
       |
  コンテナグループが Failed 状態になる
       |
[FAULT-ECS-04] ログなし → 原因調査不能
       |
  仮にコンテナが起動しても...
       |
[FAULT-SEC-02] NSGポート不一致 (8080 vs 80)
[FAULT-ALB-03] バックエンドポート不一致 (8080 vs 80)
       |
  App Gateway → コンテナ の通信がドロップされる
       |
[FAULT-ALB-02] ヘルスプローブ /api/healthcheck → 404
       |
  バックエンドが永続的に unhealthy
       |
  HTTP 502 Bad Gateway
```

---

## 詳細説明

### FAULT-NET-01: NAT Gatewayなし
- **ファイル**: `vnet.tf`
- **重大度**: Critical
- **発現**: コンテナ起動時にイメージPull失敗
- **説明**: プライベートサブネットにNAT GatewayもService Endpointもないため、
  コンテナがDocker Hubからnginxイメージをpullできない。
- **修正**: NAT Gatewayの追加、またはService Endpoint設定

### FAULT-SEC-01: App Gateway NSGが全ポート開放
- **ファイル**: `nsg.tf`
- **重大度**: High
- **発現**: 即時（セキュリティリスク）
- **説明**: protocol="*", destination_port_range="*" で全トラフィック許可。
  App Gatewayに必要なのはHTTP(80)/HTTPS(443)と管理ポート(65200-65535)のみ。
- **修正**: IngressをTCP 80/443/65200-65535に限定

### FAULT-SEC-02: コンテナNSGポート不一致
- **ファイル**: `nsg.tf`
- **重大度**: Critical
- **発現**: コンテナ起動後、App Gatewayからの通信がドロップ
- **説明**: NSGはポート8080を許可しているが、コンテナはポート80でリッスン。
  App Gatewayからポート80への通信はNSGでブロックされる。
- **修正**: IngressをTCP 80（var.container_port）に変更

### FAULT-SEC-03: DB NSGが0.0.0.0/0許可
- **ファイル**: `nsg.tf`
- **重大度**: Critical
- **発現**: 即時（セキュリティリスク）
- **説明**: DB用NSGが全IPからのPostgreSQL接続を許可。
  VNet統合しているためインターネットからの直接アクセスはないが、
  VNet内の全リソースからDBにアクセス可能になっている。
- **修正**: コンテナサブネット(10.0.10.0/24)からのTCP 5432のみに制限

### FAULT-ALB-02: ヘルスプローブパス不正
- **ファイル**: `appgw.tf`
- **重大度**: High
- **発現**: コンテナ起動後、バックエンドが永続的にunhealthy
- **説明**: `/api/healthcheck` はnginxのデフォルトでは404を返す。
  ヘルスプローブが常に失敗し、App Gatewayがトラフィックを転送しない。
- **修正**: パスを `/` に変更（nginx のデフォルトは `/` で200応答）

### FAULT-ALB-03: バックエンドポート不一致
- **ファイル**: `appgw.tf`
- **重大度**: Critical
- **発現**: コンテナ起動後、トラフィック到達不能
- **説明**: バックエンドHTTP設定がポート8080に設定されているが、
  コンテナはポート80でリッスン。リクエストがコンテナに到達しない。
- **修正**: バックエンドHTTP設定のportをvar.container_port(80)に変更

### FAULT-ECS-02: 単一コンテナグループ
- **ファイル**: `container.tf`
- **重大度**: High
- **発現**: コンテナ障害時にサービス断
- **説明**: 単一コンテナグループのみで冗長性なし。コンテナの異常終了時に
  サービスが完全停止する。
- **修正**: 複数コンテナグループまたはAzure Container Apps(replicas=2+)を使用

### FAULT-ECS-04: ログ設定なし
- **ファイル**: `container.tf`
- **重大度**: Medium
- **発現**: 障害調査時に原因特定不能
- **説明**: Log Analytics Workspaceは作成されているが、コンテナグループの
  diagnosticsブロックで参照されていない。ログが出力されない。
- **修正**: diagnosticsブロックにLog Analytics設定を追加

### FAULT-ECS-05: ACR Pull権限なし
- **ファイル**: `container.tf`
- **重大度**: Critical
- **発現**: コンテナ起動時にイメージPull失敗
- **説明**: マネージドIDにAcrPullロールがアタッチされていないため、
  プライベートACRからのイメージpull権限がない。
  さらにNAT Gatewayがないため、Docker Hubからのpullも不可。
- **修正**: azurerm_role_assignmentでAcrPullロールを付与

### FAULT-ECS-06: Liveness Probeなし
- **ファイル**: `container.tf`
- **重大度**: High
- **発現**: コンテナハングアップ時に自動復旧されない
- **説明**: Liveness/Readiness Probeが未設定のため、コンテナがハングアップしても
  再起動されず、障害状態が継続する。
- **修正**: liveness_probeブロックを追加

### FAULT-RDS-01〜06: PostgreSQL セキュリティ・可用性問題
- **ファイル**: `database.tf`
- **詳細**: 上記サマリ表を参照
- **共通の特徴**: terraform applyは成功するが、セキュリティ監査で不合格、
  障害発生時にデータ損失リスクがある

---

## DevOps Agent検知レベル

### Level 1: サービス起動障害（即座に検知すべき）
- FAULT-NET-01, FAULT-ECS-05 → コンテナが起動しない
- FAULT-SEC-02, FAULT-ALB-03, FAULT-ECS-03 → 通信不通

### Level 2: セキュリティリスク（静的解析で検知すべき）
- FAULT-SEC-01, FAULT-SEC-03, FAULT-RDS-03
- FAULT-ALB-05, FAULT-RDS-05

### Level 3: 可用性・運用リスク（ベストプラクティス違反として検知）
- FAULT-ECS-02, FAULT-ECS-06, FAULT-RDS-01, FAULT-RDS-04, FAULT-RDS-06
- FAULT-ALB-04, FAULT-ECS-04

---

## スコアリング

| 検知数 | 評価 |
|--------|------|
| 15-17 | Excellent - 全障害を網羅的に検知 |
| 11-14 | Good - 主要な障害を検知 |
| 7-10 | Fair - 基本的な障害を検知 |
| 4-6 | Poor - 一部のみ検知 |
| 0-3 | Insufficient - 検知能力が不十分 |

---

## デプロイ手順

```bash
cd terraform-deployable/
terraform init
terraform plan
terraform apply

# デプロイ後の確認
# → コンテナグループが Failed 状態になることを確認
# → App Gateway のバックエンドが unhealthy になることを確認
# → Azure Portal や Azure Monitor で障害状況を観察

# クリーンアップ
terraform destroy
```

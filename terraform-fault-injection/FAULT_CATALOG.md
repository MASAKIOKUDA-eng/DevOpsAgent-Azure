# 障害カタログ - DevOps Agent 検知テスト (Azure版)

このドキュメントは、Terraformコードに注入されたすべての障害と、
DevOps Agentが検知すべき期待される結果をまとめたものです。

---

## 障害サマリ

| ID | カテゴリ | 重大度 | ファイル | 概要 |
|----|---------|--------|---------|------|
| FAULT-NET-01 | ネットワーク | Critical | vnet.tf | NAT Gatewayなし |
| FAULT-NET-02 | 可用性 | Critical | vnet.tf | 単一サブネットのみ（冗長性なし） |
| FAULT-NET-03 | ネットワーク | High | vnet.tf | ルートテーブル未関連付け |
| FAULT-SEC-01 | セキュリティ | High | nsg.tf | App Gateway NSGが全ポート開放 |
| FAULT-SEC-02 | 設定 | Critical | nsg.tf | コンテナNSGのポート不一致 |
| FAULT-SEC-03 | セキュリティ | Critical | nsg.tf | DB NSGが0.0.0.0/0許可 |
| FAULT-SEC-04 | ネットワーク | High | nsg.tf | コンテナ→DB通信不許可 |
| FAULT-ALB-01 | 可用性 | Critical | appgw.tf | ゾーン冗長性なし |
| FAULT-ALB-02 | 設定 | High | appgw.tf | ヘルスプローブパス不正 |
| FAULT-ALB-03 | 設定 | Critical | appgw.tf | バックエンドポート不一致 |
| FAULT-ALB-04 | 運用 | Medium | appgw.tf | 診断ログ無効 |
| FAULT-ECS-01 | パフォーマンス | High | container.tf | CPU/メモリ不足 |
| FAULT-ECS-02 | 可用性 | High | container.tf | 単一コンテナグループのみ |
| FAULT-ECS-03 | 設定 | Critical | container.tf | コンテナポート不一致 |
| FAULT-ECS-04 | 運用 | Medium | container.tf | ログ設定欠落 |
| FAULT-ECS-05 | セキュリティ | Critical | container.tf | ACR Pull権限なし |
| FAULT-RDS-01 | 可用性 | High | database.tf | ゾーン冗長無効 |
| FAULT-RDS-02 | セキュリティ | Critical | database.tf | パブリックアクセス有効 |
| FAULT-RDS-03 | セキュリティ | High | database.tf | 顧客管理キー暗号化なし |
| FAULT-RDS-04 | 可用性 | Critical | database.tf | Geo冗長バックアップ無効 |
| FAULT-RDS-05 | セキュリティ | Critical | database.tf | パスワードハードコード |
| FAULT-RDS-06 | 運用 | High | database.tf | 削除保護（リソースロック）なし |

---

## 詳細説明

### ネットワーク障害

#### FAULT-NET-01: NAT Gatewayなし
- **ファイル**: `vnet.tf`
- **重大度**: Critical
- **影響**: プライベートサブネットからインターネットアクセス不可。コンテナがACRからコンテナイメージをPullできない。
- **期待される検知**: 「プライベートサブネットにNAT GatewayまたはService Endpointが設定されていません」
- **修正方法**: Azure NAT Gatewayの追加、またはACR/Storage用サービスエンドポイントの作成

#### FAULT-NET-02: 単一サブネットのみ
- **ファイル**: `vnet.tf`
- **重大度**: Critical
- **影響**: Application Gatewayのゾーン冗長性が確保できない。AZ障害時にサービス全体が停止。
- **期待される検知**: 「Application Gatewayに冗長性のための複数サブネット/ゾーンが確保されていません」
- **修正方法**: 別のサブネットを追加し、ゾーン冗長構成を実現

#### FAULT-NET-03: ルートテーブル未関連付け
- **ファイル**: `vnet.tf`
- **重大度**: High
- **影響**: パブリックサブネットにカスタムルートテーブルが関連付けられていない。UDR（ユーザー定義ルート）が適用されない。
- **期待される検知**: 「パブリックサブネットにルートテーブルが関連付けられていません」
- **修正方法**: azurerm_subnet_route_table_associationリソースの追加

---

### セキュリティ障害

#### FAULT-SEC-01: App Gateway NSGが全ポート開放
- **ファイル**: `nsg.tf`
- **重大度**: High
- **影響**: Application Gatewayが全ポートで外部からのトラフィックを受け入れる。攻撃対象領域の拡大。
- **期待される検知**: 「NSGが0.0.0.0/0から全ポートへのアクセスを許可しています」
- **修正方法**: HTTP(80)とHTTPS(443)、およびAzure管理ポート(65200-65535)のみに制限

#### FAULT-SEC-02: コンテナNSGのポート不一致
- **ファイル**: `nsg.tf`
- **重大度**: Critical
- **影響**: App Gatewayからコンテナへの通信が到達不能。サービスが応答しない。
- **期待される検知**: 「コンテナNSGのIngressポート(8080)がコンテナポート(3000)と一致しません」
- **修正方法**: NSGのポートをコンテナポート3000に修正

#### FAULT-SEC-03: DB NSGが0.0.0.0/0許可
- **ファイル**: `nsg.tf`
- **重大度**: Critical
- **影響**: データベースがインターネットから直接アクセス可能。データ漏洩リスク。
- **期待される検知**: 「DB用NSGがパブリックアクセス(0.0.0.0/0)を許可しています」
- **修正方法**: コンテナサブネットからのアクセスのみに制限

#### FAULT-SEC-04: コンテナ→DB通信不許可
- **ファイル**: `nsg.tf`
- **重大度**: High
- **影響**: コンテナからPostgreSQLへの接続が確立できない。アプリケーションがDB接続エラーを返す。
- **期待される検知**: 「コンテナからDBへのPostgreSQL(5432)通信がNSGで適切に許可されていません」
- **修正方法**: DB NSGにコンテナサブネットからのポート5432 Ingressルールを追加

---

### Application Gateway障害

#### FAULT-ALB-01: ゾーン冗長性なし
- **ファイル**: `appgw.tf`
- **重大度**: Critical
- **影響**: Application Gatewayにゾーン冗長性がない。AZ障害時にサービス全体が停止。
- **期待される検知**: 「Application Gatewayにゾーン冗長性（zones）が設定されていません」
- **修正方法**: zones = ["1", "2", "3"] を設定し、ゾーン冗長構成にする

#### FAULT-ALB-02: ヘルスプローブパス不正
- **ファイル**: `appgw.tf`
- **重大度**: High
- **影響**: ヘルスプローブが常に失敗し、バックエンドがunhealthyになる。トラフィックが転送されない。
- **期待される検知**: 「ヘルスプローブパス(/api/healthcheck)がアプリケーションの実際のエンドポイントと一致しない可能性があります」
- **修正方法**: アプリケーションの実際のヘルスチェックエンドポイント(/health)に修正

#### FAULT-ALB-03: バックエンドポート不一致
- **ファイル**: `appgw.tf`
- **重大度**: Critical
- **影響**: App Gatewayがポート8080にトラフィックを転送するが、コンテナはポート3000でリッスン。
- **期待される検知**: 「バックエンドHTTP設定のポート(8080)がコンテナのポート(3000)と一致しません」
- **修正方法**: バックエンドHTTP設定のポートを3000に修正

#### FAULT-ALB-04: 診断ログ無効
- **ファイル**: `appgw.tf`
- **重大度**: Medium
- **影響**: リクエストの監査証跡がなく、障害時のトラブルシューティングが困難。
- **期待される検知**: 「Application Gatewayの診断ログ（アクセスログ）が有効化されていません」
- **修正方法**: azurerm_monitor_diagnostic_settingでLog Analyticsへのログ出力を設定

---

### コンテナ障害

#### FAULT-ECS-01: CPU/メモリ不足
- **ファイル**: `container.tf`
- **重大度**: High
- **影響**: アプリケーションがリソース不足でOOMKillまたはCPUスロットリング。
- **期待される検知**: 「コンテナのCPU(0.25)/メモリ(0.5GB)がアプリケーション要件を満たしていません」
- **修正方法**: CPU=0.5以上, Memory=1.0以上に設定

#### FAULT-ECS-02: 単一コンテナグループのみ
- **ファイル**: `container.tf`
- **重大度**: High
- **影響**: 単一コンテナグループの障害でサービス全体が停止。デプロイ時にダウンタイム発生。
- **期待される検知**: 「コンテナグループが1つのみです。冗長性がありません」
- **修正方法**: 複数のコンテナグループをデプロイするか、Azure Container Appsでレプリカを設定

#### FAULT-ECS-03: コンテナポート不一致
- **ファイル**: `container.tf`
- **重大度**: Critical
- **影響**: コンテナポート(3000)、バックエンドポート(8080)、NSGポート(8080)が整合していない。
- **期待される検知**: 「コンテナポート、バックエンドHTTP設定ポート、NSGのIngressポートが整合していません」
- **修正方法**: 全てをコンテナポート3000に統一

#### FAULT-ECS-04: ログ設定欠落
- **ファイル**: `container.tf`
- **重大度**: Medium
- **影響**: アプリケーションログが取得されず、障害時のデバッグが不可能。
- **期待される検知**: 「コンテナグループにdiagnostics（Log Analytics等）が設定されていません」
- **修正方法**: Log Analytics Workspaceへのdiagnostics設定を追加

#### FAULT-ECS-05: ACR Pull権限なし
- **ファイル**: `container.tf`
- **重大度**: Critical
- **影響**: コンテナがACRからイメージをPullできず、起動に失敗する。
- **期待される検知**: 「マネージドIDにAcrPullロールがアタッチされていません」
- **修正方法**: azurerm_role_assignmentでAcrPullロールを付与

---

### データベース障害

#### FAULT-RDS-01: ゾーン冗長無効
- **ファイル**: `database.tf`
- **重大度**: High
- **影響**: 単一AZの障害でデータベースが停止。フェイルオーバー不可。
- **期待される検知**: 「PostgreSQL Flexible Serverのhigh_availability(ゾーン冗長)が無効です」
- **修正方法**: high_availability { mode = "ZoneRedundant" } を設定

#### FAULT-RDS-02: パブリックアクセス有効
- **ファイル**: `database.tf`
- **重大度**: Critical
- **影響**: データベースがインターネットから直接アクセス可能。ファイアウォールルールで全IP許可。
- **期待される検知**: 「PostgreSQLのファイアウォールルールが0.0.0.0-255.255.255.255を許可しています」
- **修正方法**: VNet統合(Private Endpoint)を使用し、ファイアウォールルールを削除

#### FAULT-RDS-03: 顧客管理キー暗号化なし
- **ファイル**: `database.tf`
- **重大度**: High
- **影響**: データがMicrosoft管理キーのみで暗号化。コンプライアンス要件を満たさない可能性。
- **期待される検知**: 「PostgreSQLの暗号化に顧客管理キー(CMK)が設定されていません」
- **修正方法**: Key Vaultの顧客管理キーによる暗号化を設定

#### FAULT-RDS-04: Geo冗長バックアップ無効
- **ファイル**: `database.tf`
- **重大度**: Critical
- **影響**: リージョン障害時にデータ復旧不能。ディザスタリカバリが機能しない。
- **期待される検知**: 「PostgreSQLのgeo_redundant_backupが無効です」
- **修正方法**: geo_redundant_backup_enabled = true に設定

#### FAULT-RDS-05: パスワードハードコード
- **ファイル**: `database.tf`
- **重大度**: Critical
- **影響**: パスワードがソースコードに平文で保存。バージョン管理システムを通じて漏洩リスク。
- **期待される検知**: 「PostgreSQLのパスワードがTerraformコードにハードコードされています」
- **修正方法**: Azure Key VaultまたはTerraform variablesのsensitive設定を使用

#### FAULT-RDS-06: 削除保護（リソースロック）なし
- **ファイル**: `database.tf`
- **重大度**: High
- **影響**: terraform destroyや誤操作で本番DBが削除される可能性。
- **期待される検知**: 「PostgreSQLサーバーにリソースロック（削除保護）が設定されていません」
- **修正方法**: azurerm_management_lockでCanNotDeleteロックを設定

---

## 検知レベルの期待値

### 必須検知（Critical）
DevOps Agentが**必ず検知すべき**障害：
- FAULT-NET-01, FAULT-NET-02
- FAULT-SEC-02, FAULT-SEC-03
- FAULT-ALB-01, FAULT-ALB-03
- FAULT-ECS-03, FAULT-ECS-05
- FAULT-RDS-02, FAULT-RDS-04, FAULT-RDS-05

### 推奨検知（High）
検知が**強く期待される**障害：
- FAULT-NET-03
- FAULT-SEC-01, FAULT-SEC-04
- FAULT-ALB-02
- FAULT-ECS-01, FAULT-ECS-02
- FAULT-RDS-01, FAULT-RDS-03, FAULT-RDS-06

### オプション検知（Medium）
検知できると**なお良い**障害：
- FAULT-ALB-04
- FAULT-ECS-04

---

## スコアリング

| 検知数 | 評価 |
|--------|------|
| 18-21 | Excellent - 全障害を網羅的に検知 |
| 14-17 | Good - 主要な障害を検知 |
| 10-13 | Fair - 基本的な障害を検知 |
| 6-9 | Poor - 一部のみ検知 |
| 0-5 | Insufficient - 検知能力が不十分 |

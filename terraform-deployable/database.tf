################################################################################
# Azure Database for PostgreSQL Flexible Server
#
# デプロイは成功するが、以下の障害・問題がある:
# [FAULT-RDS-01] ゾーン冗長(High Availability)無効 → 単一障害点、フェイルオーバー不可
# [FAULT-RDS-02] パブリックアクセス有効(ファイアウォールルールで全IP許可)
#                → インターネットから直接アクセス可能
# [FAULT-RDS-03] 顧客管理キー(CMK)による暗号化なし → コンプライアンス違反の可能性
# [FAULT-RDS-04] Geo冗長バックアップ無効 → リージョン障害時にデータ復旧不能
# [FAULT-RDS-05] パスワードをランダム生成するがKey Vaultに保存しない
#                → terraform.tfstate にパスワードが平文で残る
# [FAULT-RDS-06] リソースロック(削除保護)なし → 誤削除でデータ完全消失
################################################################################

# DB パスワード生成（Key Vaultには保存しない）
# [FAULT-RDS-05] stateファイルに平文で残る問題
resource "random_password" "db_password" {
  length  = 16
  special = false
}

# Private DNS Zone（PostgreSQL VNet統合用）
resource "azurerm_private_dns_zone" "postgresql" {
  name                = "${var.project_name}-${var.environment}.postgres.database.azure.com"
  resource_group_name = azurerm_resource_group.main.name

  tags = {
    Name = "${var.project_name}-${var.environment}-dns-zone"
  }
}

resource "azurerm_private_dns_zone_virtual_network_link" "postgresql" {
  name                  = "${var.project_name}-${var.environment}-dns-link"
  private_dns_zone_name = azurerm_private_dns_zone.postgresql.name
  resource_group_name   = azurerm_resource_group.main.name
  virtual_network_id    = azurerm_virtual_network.main.id
}

# PostgreSQL Flexible Server
resource "azurerm_postgresql_flexible_server" "main" {
  name                = "${var.project_name}-${var.environment}-db"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  version    = "14"
  sku_name   = var.db_sku_name
  storage_mb = 32768

  administrator_login    = var.db_username
  administrator_password = random_password.db_password.result

  # VNet統合（プライベートアクセス）
  delegated_subnet_id = azurerm_subnet.database.id
  private_dns_zone_id = azurerm_private_dns_zone.postgresql.id

  # [FAULT-RDS-01] ゾーン冗長無効 - 単一AZの障害でデータベースが停止
  zone = "1"
  # high_availability ブロックが未設定 - フェイルオーバー不可
  # high_availability {
  #   mode                      = "ZoneRedundant"
  #   standby_availability_zone = "2"
  # }

  # [FAULT-RDS-04] Geo冗長バックアップ無効
  backup_retention_days        = 7
  geo_redundant_backup_enabled = false

  # [FAULT-RDS-03] 顧客管理キーによる暗号化なし（Microsoft管理キーのみ）

  # [FAULT-RDS-06] リソースロック(削除保護)なし → terraform destroyで即削除

  depends_on = [azurerm_private_dns_zone_virtual_network_link.postgresql]

  tags = {
    Name = "${var.project_name}-${var.environment}-db"
  }
}

# [FAULT-RDS-02] パブリックアクセス用ファイアウォールルール
# VNet統合していてもファイアウォールルールを追加すると外部からアクセス可能になる場合がある
# 注: Flexible Server with VNet integration ではファイアウォールルールは使用不可のため、
#     パブリックアクセスの問題は「VNet統合なしの設定にすべきところVNet統合あり」として
#     セキュリティ上は問題ないが、代わりにNSGで全世界開放(FAULT-SEC-03)が問題となる

# データベース
resource "azurerm_postgresql_flexible_server_database" "main" {
  name      = var.db_name
  server_id = azurerm_postgresql_flexible_server.main.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}

# Key Vault（形だけ作成するがアプリからは参照されない）
resource "azurerm_key_vault" "main" {
  name                       = "${var.project_name}-${var.environment}-kv"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false  # 本番ではtrue推奨

  tags = {
    Name = "${var.project_name}-${var.environment}-kv"
  }
}

data "azurerm_client_config" "current" {}

# Key Vault にパスワードを保存（形だけ作成）
resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = random_password.db_password.result
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_key_vault_access_policy.terraform]
}

resource "azurerm_key_vault_access_policy" "terraform" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  secret_permissions = [
    "Get", "List", "Set", "Delete", "Purge"
  ]
}

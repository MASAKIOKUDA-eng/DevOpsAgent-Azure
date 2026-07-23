################################################################################
# Azure Database for PostgreSQL Flexible Server
#
# 注入された障害:
# [FAULT-RDS-01] ゾーン冗長無効 - 単一障害点
# [FAULT-RDS-02] パブリックアクセス有効 - インターネットからDB直接アクセス可能
# [FAULT-RDS-03] ストレージ暗号化の顧客管理キーなし（デフォルトのみ）
# [FAULT-RDS-04] 自動バックアップ保持期間が最小 - データ復旧困難
# [FAULT-RDS-05] パスワードがハードコード - セキュリティリスク
# [FAULT-RDS-06] 削除保護なし
################################################################################

# PostgreSQL Flexible Server
resource "azurerm_postgresql_flexible_server" "main" {
  name                = "${var.project_name}-db"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # エンジン設定
  version            = "14"
  sku_name           = "B_Standard_B1ms"  # 本番には不十分なスペック (Burstable)
  storage_mb         = 32768              # 32GB - オートスケーリング無効

  # [FAULT-RDS-05] パスワードがTerraformコードにハードコード
  administrator_login    = "admin"
  administrator_password = "password123"

  # [FAULT-RDS-01] ゾーン冗長無効 - 単一AZの障害でデータベースが停止
  zone = "1"
  # high_availability ブロックが未設定 - フェイルオーバー不可
  # 本来は以下が必要:
  # high_availability {
  #   mode                      = "ZoneRedundant"
  #   standby_availability_zone = "2"
  # }

  # [FAULT-RDS-02] パブリックアクセス有効 - インターネットから直接アクセス可能
  # プライベートアクセス(VNet統合)ではなくパブリックアクセスを使用
  # 本来は delegated_subnet_id と private_dns_zone_id を設定すべき


  # [FAULT-RDS-04] バックアップ保持期間が最小値(7日) - 長期復旧不能
  backup_retention_days = 7
  # geo_redundant_backup が無効 - リージョン障害時に復旧不能
  geo_redundant_backup_enabled = false

  # [FAULT-RDS-03] 顧客管理キーによる暗号化なし
  # 本来は以下が必要:
  # customer_managed_key {
  #   key_vault_key_id                  = azurerm_key_vault_key.db.id
  #   primary_user_assigned_identity_id = azurerm_user_assigned_identity.db.id
  # }

  tags = {
    Name = "${var.project_name}-db"
  }
}

# [FAULT-RDS-02] パブリックアクセスのファイアウォールルール - 全世界からアクセス許可
resource "azurerm_postgresql_flexible_server_firewall_rule" "allow_all" {
  name             = "AllowAll"
  server_id        = azurerm_postgresql_flexible_server.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "255.255.255.255"
}

# データベース
resource "azurerm_postgresql_flexible_server_database" "main" {
  name      = "myapp"
  server_id = azurerm_postgresql_flexible_server.main.id
  charset   = "UTF8"
  collation = "ja_JP.utf8"
}

# [FAULT-RDS-06] 削除保護なし
# azurerm_postgresql_flexible_server にはネイティブの deletion_protection がないため、
# Azure Resource Lock を使用すべきだが設定されていない
# 本来は以下が必要:
# resource "azurerm_management_lock" "db_lock" {
#   name       = "${var.project_name}-db-lock"
#   scope      = azurerm_postgresql_flexible_server.main.id
#   lock_level = "CanNotDelete"
#   notes      = "Protect production database from accidental deletion"
# }

# パフォーマンスインサイト/監視なし
# 本来は以下が必要:
# resource "azurerm_monitor_diagnostic_setting" "db" {
#   name                       = "${var.project_name}-db-diag"
#   target_resource_id         = azurerm_postgresql_flexible_server.main.id
#   log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
#
#   enabled_log {
#     category = "PostgreSQLLogs"
#   }
#   metric {
#     category = "AllMetrics"
#   }
# }

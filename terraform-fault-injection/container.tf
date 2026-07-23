################################################################################
# Azure Container Instances (ACI)
#
# 注入された障害:
# [FAULT-ECS-01] コンテナのCPU/メモリが極端に不足
# [FAULT-ECS-02] レプリカ数1で冗長性なし（単一コンテナグループ）
# [FAULT-ECS-03] コンテナポート(3000)とバックエンドポート(8080)の不一致
# [FAULT-ECS-04] ログ設定が欠落 - Log Analyticsへの出力なし
# [FAULT-ECS-05] マネージドIDにACR Pull権限がない
################################################################################

# ユーザー割り当てマネージドID
# [FAULT-ECS-05] ACR Pull権限がないため、イメージ取得に失敗する
resource "azurerm_user_assigned_identity" "container" {
  name                = "${var.project_name}-container-identity"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  tags = {
    Name = "${var.project_name}-container-identity"
  }
}

# [FAULT-ECS-05] 本来は AcrPull ロールをアタッチすべき
# resource "azurerm_role_assignment" "acr_pull" {
#   scope                = azurerm_container_registry.main.id
#   role_definition_name = "AcrPull"
#   principal_id         = azurerm_user_assigned_identity.container.principal_id
# }

# コンテナグループ
# [FAULT-ECS-01] CPU: 0.25, Memory: 0.5 は Node.js アプリには不十分
# [FAULT-ECS-02] 単一コンテナグループのみ - 冗長性なし
# [FAULT-ECS-03] コンテナポート3000だがバックエンドは8080を期待
resource "azurerm_container_group" "app" {
  name                = "${var.project_name}-container-group"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  ip_address_type     = "Private"
  subnet_ids          = [azurerm_subnet.private_a.id]

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.container.id]
  }

  # [FAULT-ECS-02] 単一コンテナグループのみ - AZ障害やコンテナ障害でサービス全体停止
  # 本来は複数のコンテナグループまたはAzure Container Appsで冗長化すべき

  container {
    name   = "app"
    image  = "myregistry.azurecr.io/myapp:latest"

    # [FAULT-ECS-01] CPU/メモリが極端に不足
    cpu    = 0.25   # 極端に少ない - Node.jsアプリには最低0.5が推奨
    memory = 0.5    # 極端に少ない - 最低1.0が推奨

    # [FAULT-ECS-03] コンテナはポート3000だが、App Gatewayはポート8080にヘルスチェック
    ports {
      port     = 3000
      protocol = "TCP"
    }

    environment_variables = {
      PORT = "3000"
      # DBの接続情報をハードコード - Key Vaultを使うべき
      DATABASE_URL = "postgresql://admin:password123@${var.project_name}-db.postgres.database.azure.com:5432/myapp"
    }

    # [FAULT-ECS-04] ログ設定なし - 障害時のデバッグ不能
    # 本来は以下のdiagnosticsブロックが必要:
    # diagnostics {
    #   log_analytics {
    #     workspace_id  = azurerm_log_analytics_workspace.main.workspace_id
    #     workspace_key = azurerm_log_analytics_workspace.main.primary_shared_key
    #   }
    # }
  }

  # [FAULT-ECS-04] diagnosticsブロックが欠落 - Log Analyticsへのログ出力なし
  # diagnostics {
  #   log_analytics {
  #     workspace_id  = azurerm_log_analytics_workspace.main.workspace_id
  #     workspace_key = azurerm_log_analytics_workspace.main.primary_shared_key
  #   }
  # }

  # restart_policy = "Always" はデフォルトだが、ヘルスチェック/Liveness Probeなし
  restart_policy = "Always"

  tags = {
    Name = "${var.project_name}-container-group"
  }
}

# [FAULT-ECS-04] Log Analytics Workspaceが存在しない
# 本来は以下が必要:
# resource "azurerm_log_analytics_workspace" "main" {
#   name                = "${var.project_name}-law"
#   location            = azurerm_resource_group.main.location
#   resource_group_name = azurerm_resource_group.main.name
#   sku                 = "PerGB2018"
#   retention_in_days   = 30
# }

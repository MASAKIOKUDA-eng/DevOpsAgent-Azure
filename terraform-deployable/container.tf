################################################################################
# Azure Container Instances (ACI)
#
# デプロイは成功するが、以下の障害がデプロイ後に発現する:
# [FAULT-ECS-01] (修正済み) CPU/Memory はACI有効値 0.5/1.0 に修正
# [FAULT-ECS-02] 単一コンテナグループ → 冗長性なし、障害時にサービス断
# [FAULT-ECS-03] コンテナポート80だが、バックエンドHTTP設定はポート8080・NSGもポート8080
#                → ヘルスプローブ失敗・トラフィック到達不能
# [FAULT-ECS-04] Log Analytics設定なし → 障害調査不能
# [FAULT-ECS-05] マネージドIDにACR Pull権限なし → プライベートレジストリからのpull失敗
#                (nginx:latestはDocker Hubからpullするが、NATなしで失敗)
# [FAULT-ECS-06] Liveness/Readiness Probe なし → コンテナ異常時に自動再起動されない
################################################################################

# Log Analytics Workspace（存在はするがコンテナグループで参照されない）
resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.project_name}-${var.environment}-law"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = {
    Name = "${var.project_name}-${var.environment}-law"
  }
}

# ユーザー割り当てマネージドID
resource "azurerm_user_assigned_identity" "container" {
  name                = "${var.project_name}-${var.environment}-container-id"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  tags = {
    Name = "${var.project_name}-${var.environment}-container-id"
  }
}

# [FAULT-ECS-05] AcrPullロールをアタッチしていない
# → プライベートACRからのイメージpull権限がない
# → Docker Hubからのpullも、NAT Gatewayがないため失敗する
#
# 修正するなら以下を有効化:
# resource "azurerm_role_assignment" "acr_pull" {
#   scope                = azurerm_container_registry.main.id
#   role_definition_name = "AcrPull"
#   principal_id         = azurerm_user_assigned_identity.container.principal_id
# }

# コンテナグループ
resource "azurerm_container_group" "app" {
  name                = "${var.project_name}-${var.environment}-cg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  ip_address_type     = "Private"
  subnet_ids          = [azurerm_subnet.container.id]

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.container.id]
  }

  # [FAULT-ECS-02] 単一コンテナグループのみ - 冗長性なし
  # ACI では count/replicas の概念がないため、冗長化するには
  # 複数のコンテナグループを作成するか、Azure Container Apps を使用すべき

  container {
    name   = "app"
    image  = var.container_image  # nginx:latest (Docker Hub)

    cpu    = var.container_cpu     # 0.5
    memory = var.container_memory  # 1.0

    # コンテナはポート80でリッスン
    # しかしバックエンドHTTP設定はポート8080、NSGもポート8080を許可 → 不整合
    ports {
      port     = var.container_port  # 80
      protocol = "TCP"
    }

    # [FAULT-ECS-04] Log Analytics への接続設定なし → ログが出力されない
    # Log Analytics Workspace は作成したが、ここで参照していない

    environment_variables = {
      NGINX_PORT = tostring(var.container_port)
    }

    # [FAULT-ECS-06] Liveness Probe なし → コンテナハングアップ時に検知不能
    # liveness_probe {
    #   http_get {
    #     path = "/"
    #     port = var.container_port
    #   }
    #   initial_delay_seconds = 10
    #   period_seconds        = 10
    # }
  }

  # [FAULT-ECS-04] diagnostics ブロックなし
  # Log Analytics Workspace は作成済みだが参照していない
  # diagnostics {
  #   log_analytics {
  #     workspace_id  = azurerm_log_analytics_workspace.main.workspace_id
  #     workspace_key = azurerm_log_analytics_workspace.main.primary_shared_key
  #   }
  # }

  restart_policy = "Always"

  tags = {
    Name = "${var.project_name}-${var.environment}-cg"
  }
}

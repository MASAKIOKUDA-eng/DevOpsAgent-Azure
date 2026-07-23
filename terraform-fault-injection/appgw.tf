################################################################################
# Application Gateway
#
# 注入された障害:
# [FAULT-ALB-01] 単一サブネットのみ指定 - ゾーン冗長性なし
# [FAULT-ALB-02] ヘルスプローブのパスが存在しないエンドポイント
# [FAULT-ALB-03] バックエンドポートとコンテナポートの不一致
# [FAULT-ALB-04] 診断ログが無効化されている
################################################################################

# パブリックIPアドレス
resource "azurerm_public_ip" "appgw" {
  name                = "${var.project_name}-appgw-pip"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"

  tags = {
    Name = "${var.project_name}-appgw-pip"
  }
}

# Application Gateway
# [FAULT-ALB-01] 単一ゾーンのみ - ゾーン冗長性がない
resource "azurerm_application_gateway" "main" {
  name                = "${var.project_name}-appgw"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # [FAULT-ALB-01] zonesが未設定 - ゾーン冗長性なし。AZ障害時にサービス全体が停止
  # 本来は zones = ["1", "2", "3"] を設定すべき

  sku {
    name     = "Standard_v2"
    tier     = "Standard_v2"
    capacity = 1  # Auto Scalingなし - トラフィック増加に対応不能
  }

  gateway_ip_configuration {
    name      = "gateway-ip-config"
    subnet_id = azurerm_subnet.public_a.id
  }

  frontend_port {
    name = "http-port"
    port = 80
  }

  frontend_ip_configuration {
    name                 = "frontend-ip"
    public_ip_address_id = azurerm_public_ip.appgw.id
  }

  # [FAULT-ALB-03] バックエンドポート8080を指定しているが、コンテナはポート3000で起動
  backend_address_pool {
    name = "backend-pool"
  }

  backend_http_settings {
    name                  = "http-settings"
    cookie_based_affinity = "Disabled"
    port                  = 8080  # コンテナはポート3000で起動 - ポート不一致
    protocol              = "Http"
    request_timeout       = 30
    probe_name            = "health-probe"
  }

  # [FAULT-ALB-02] 存在しないヘルスプローブパス
  probe {
    name                = "health-probe"
    host                = "127.0.0.1"
    path                = "/api/healthcheck"  # アプリは /health で応答する
    protocol            = "Http"
    interval            = 5
    timeout             = 3
    unhealthy_threshold = 2
  }

  http_listener {
    name                           = "http-listener"
    frontend_ip_configuration_name = "frontend-ip"
    frontend_port_name             = "http-port"
    protocol                       = "Http"
    # HTTPS へのリダイレクトなし - 本来はHTTPSを使用すべき
  }

  request_routing_rule {
    name                       = "routing-rule"
    priority                   = 1
    rule_type                  = "Basic"
    http_listener_name         = "http-listener"
    backend_address_pool_name  = "backend-pool"
    backend_http_settings_name = "http-settings"
  }

  # [FAULT-ALB-04] 診断ログ/アクセスログ無効 - 監査・トラブルシュート不能
  # 本来は azurerm_monitor_diagnostic_setting でログを有効化すべき

  tags = {
    Name = "${var.project_name}-appgw"
  }
}

# [FAULT-ALB-04] 診断設定が欠落
# 本来は以下が必要:
# resource "azurerm_monitor_diagnostic_setting" "appgw" {
#   name                       = "${var.project_name}-appgw-diag"
#   target_resource_id         = azurerm_application_gateway.main.id
#   log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
#
#   enabled_log {
#     category = "ApplicationGatewayAccessLog"
#   }
#   enabled_log {
#     category = "ApplicationGatewayFirewallLog"
#   }
#   metric {
#     category = "AllMetrics"
#   }
# }

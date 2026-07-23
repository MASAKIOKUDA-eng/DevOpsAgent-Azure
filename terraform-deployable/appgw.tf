################################################################################
# Application Gateway
#
# デプロイは成功するが、以下の障害がデプロイ後に発現する:
# [FAULT-ALB-01] (修正済み) サブネット設定は正常でデプロイは通る
# [FAULT-ALB-02] ヘルスプローブパスが /api/healthcheck → nginx は /api/healthcheck に
#                応答しないため、バックエンドが常に unhealthy
# [FAULT-ALB-03] バックエンドHTTP設定のポートが 8080 → コンテナはポート 80
#                → ヘルスプローブ/リクエスト転送が到達しない
# [FAULT-ALB-04] 診断ログ無効 → 障害時のトラブルシュート困難
# [FAULT-ALB-05] HTTPのみでHTTPSなし → 通信が暗号化されない
################################################################################

# パブリックIPアドレス
resource "azurerm_public_ip" "appgw" {
  name                = "${var.project_name}-${var.environment}-appgw-pip"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"

  tags = {
    Name = "${var.project_name}-${var.environment}-appgw-pip"
  }
}

# Application Gateway（デプロイ要件を満たす正常な構成）
resource "azurerm_application_gateway" "main" {
  name                = "${var.project_name}-${var.environment}-appgw"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  sku {
    name     = "Standard_v2"
    tier     = "Standard_v2"
    capacity = 1
  }

  gateway_ip_configuration {
    name      = "gateway-ip-config"
    subnet_id = azurerm_subnet.appgw.id
  }

  frontend_port {
    name = "http-port"
    port = 80
  }

  frontend_ip_configuration {
    name                 = "frontend-ip"
    public_ip_address_id = azurerm_public_ip.appgw.id
  }

  backend_address_pool {
    name = "backend-pool"
  }

  # [FAULT-ALB-03] ポート8080を指定 → コンテナはポート80でリッスン → 不通
  backend_http_settings {
    name                  = "http-settings"
    cookie_based_affinity = "Disabled"
    port                  = 8080
    protocol              = "Http"
    request_timeout       = 30
    probe_name            = "health-probe"
  }

  # [FAULT-ALB-02] 存在しないヘルスプローブパス
  probe {
    name                = "health-probe"
    host                = "127.0.0.1"
    path                = "/api/healthcheck"
    protocol            = "Http"
    interval            = 30
    timeout             = 5
    unhealthy_threshold = 3
  }

  # [FAULT-ALB-05] HTTPのみ - HTTPSリダイレクトなし
  http_listener {
    name                           = "http-listener"
    frontend_ip_configuration_name = "frontend-ip"
    frontend_port_name             = "http-port"
    protocol                       = "Http"
  }

  request_routing_rule {
    name                       = "routing-rule"
    priority                   = 1
    rule_type                  = "Basic"
    http_listener_name         = "http-listener"
    backend_address_pool_name  = "backend-pool"
    backend_http_settings_name = "http-settings"
  }

  # [FAULT-ALB-04] 診断ログ設定なし

  tags = {
    Name = "${var.project_name}-${var.environment}-appgw"
  }
}

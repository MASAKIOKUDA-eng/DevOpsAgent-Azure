################################################################################
# ネットワークセキュリティグループ (NSG)
#
# デプロイは成功するが、以下の障害がデプロイ後に発現する:
# [FAULT-SEC-01] App Gateway NSGが全ポート・全プロトコルを0.0.0.0/0から許可（過剰許可）
# [FAULT-SEC-02] コンテナNSGがポート8080を許可 → コンテナはポート80でリッスン（不一致）
#                → App Gatewayからコンテナへのトラフィックがドロップされる
# [FAULT-SEC-03] DB NSGが0.0.0.0/0からポート5432を許可（パブリック公開）
# [FAULT-SEC-04] DB NSGにコンテナサブネットからの明示的許可がない
#                → 0.0.0.0/0で結果的に通るが、ベストプラクティス違反
################################################################################

# Application Gateway用NSG
# [FAULT-SEC-01] 全ポート・全プロトコルを許可 - 攻撃対象領域が最大化
resource "azurerm_network_security_group" "appgw" {
  name                = "${var.project_name}-${var.environment}-appgw-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # 全トラフィック許可 - 本来はHTTP(80)/HTTPS(443)/管理ポート(65200-65535)のみにすべき
  security_rule {
    name                       = "AllowAllInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # Application Gatewayの管理トラフィック用（必須: これがないとデプロイ失敗する場合あり）
  security_rule {
    name                       = "AllowGatewayManager"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "65200-65535"
    source_address_prefix      = "GatewayManager"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowAllOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-appgw-nsg"
  }
}

# コンテナ用NSG
# [FAULT-SEC-02] ポート8080のみ許可 - コンテナはポート80で起動するため通信不通
resource "azurerm_network_security_group" "container" {
  name                = "${var.project_name}-${var.environment}-container-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowFromAppGatewayPort8080"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8080"
    source_address_prefix      = "10.0.1.0/24"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowAllOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-container-nsg"
  }
}

# Database用NSG
# [FAULT-SEC-03] 0.0.0.0/0からのPostgreSQLアクセスを許可 - 重大なセキュリティリスク
# [FAULT-SEC-04] コンテナサブネットからの明示的許可がない（0.0.0.0/0で事実上通るが非推奨）
resource "azurerm_network_security_group" "database" {
  name                = "${var.project_name}-${var.environment}-db-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowPostgreSQLFromAnywhere"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "5432"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowAllOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-db-nsg"
  }
}

# NSGのサブネット関連付け
resource "azurerm_subnet_network_security_group_association" "appgw" {
  subnet_id                 = azurerm_subnet.appgw.id
  network_security_group_id = azurerm_network_security_group.appgw.id
}

resource "azurerm_subnet_network_security_group_association" "container" {
  subnet_id                 = azurerm_subnet.container.id
  network_security_group_id = azurerm_network_security_group.container.id
}

resource "azurerm_subnet_network_security_group_association" "database" {
  subnet_id                 = azurerm_subnet.database.id
  network_security_group_id = azurerm_network_security_group.database.id
}

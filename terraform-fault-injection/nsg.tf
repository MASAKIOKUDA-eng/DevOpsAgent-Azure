################################################################################
# ネットワークセキュリティグループ (NSG)
#
# 注入された障害:
# [FAULT-SEC-01] Application GatewayのNSGが全ポート開放 (0.0.0.0/0 全許可)
# [FAULT-SEC-02] コンテナのNSGがApp Gatewayからのトラフィックを許可していない（ポート不一致）
# [FAULT-SEC-03] DBのNSGが0.0.0.0/0からのアクセスを許可（パブリック公開）
# [FAULT-SEC-04] コンテナからDBへの通信がNSGで許可されていない
################################################################################

# Application Gateway用NSG
# [FAULT-SEC-01] 全ポートを0.0.0.0/0に開放 - 本来はHTTP/HTTPSのみにすべき
resource "azurerm_network_security_group" "appgw" {
  name                = "${var.project_name}-appgw-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # 全トラフィック許可 - 本来はport 80, 443のみ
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
    Name = "${var.project_name}-appgw-nsg"
  }
}

# コンテナ用NSG
# [FAULT-SEC-02] App Gatewayからのポート8080を許可しているが、コンテナはポート3000で起動
resource "azurerm_network_security_group" "container" {
  name                = "${var.project_name}-container-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # ポート不一致: App Gatewayはポート3000にフォワードするが、NSGはポート8080のみ許可
  security_rule {
    name                       = "AllowFromAppGateway"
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
    Name = "${var.project_name}-container-nsg"
  }
}

# Database用NSG
# [FAULT-SEC-03] 0.0.0.0/0からのアクセスを許可 - DBがパブリックに公開
# [FAULT-SEC-04] コンテナサブネットからのアクセスではなく全世界に開放
resource "azurerm_network_security_group" "database" {
  name                = "${var.project_name}-db-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # [FAULT-SEC-03] 全世界からDBポートへのアクセスを許可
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
    Name = "${var.project_name}-db-nsg"
  }
}

# NSGのサブネット関連付け
resource "azurerm_subnet_network_security_group_association" "public_a" {
  subnet_id                 = azurerm_subnet.public_a.id
  network_security_group_id = azurerm_network_security_group.appgw.id
}

resource "azurerm_subnet_network_security_group_association" "private_a" {
  subnet_id                 = azurerm_subnet.private_a.id
  network_security_group_id = azurerm_network_security_group.container.id
}

resource "azurerm_subnet_network_security_group_association" "private_b" {
  subnet_id                 = azurerm_subnet.private_b.id
  network_security_group_id = azurerm_network_security_group.database.id
}

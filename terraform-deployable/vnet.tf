################################################################################
# VNet & ネットワーク構成
#
# デプロイは成功するが、以下の障害がデプロイ後に発現する:
# [FAULT-NET-01] NAT Gatewayなし → プライベートサブネットからインターネット不通
#                → コンテナがDocker Hubからイメージをpullできない
# [FAULT-NET-02] (修正済み) Application Gatewayサブネットは正常に設定
# [FAULT-NET-03] (修正済み) ルートテーブル関連付け済み
################################################################################

# VNet
resource "azurerm_virtual_network" "main" {
  name                = "${var.project_name}-${var.environment}-vnet"
  address_space       = [var.vnet_cidr]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  tags = {
    Name = "${var.project_name}-${var.environment}-vnet"
  }
}

################################################################################
# パブリックサブネット（Application Gateway用）
################################################################################

resource "azurerm_subnet" "appgw" {
  name                 = "${var.project_name}-${var.environment}-appgw-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

################################################################################
# プライベートサブネット（コンテナ用）
# [FAULT-NET-01] NAT Gatewayがないため、ここに配置されたコンテナは
#   インターネットにアクセスできない。Docker Hubからのイメージpull失敗の原因となる。
################################################################################

resource "azurerm_subnet" "container" {
  name                 = "${var.project_name}-${var.environment}-container-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.10.0/24"]

  delegation {
    name = "container-delegation"
    service_delegation {
      name    = "Microsoft.ContainerInstance/containerGroups"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}

# データベース用サブネット（delegated subnet - NSGは関連付けない）
resource "azurerm_subnet" "database" {
  name                 = "${var.project_name}-${var.environment}-db-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.20.0/24"]

  delegation {
    name = "postgresql-delegation"
    service_delegation {
      name    = "Microsoft.DBforPostgreSQL/flexibleServers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

################################################################################
# ルートテーブル
################################################################################

# プライベート用ルートテーブル
# [FAULT-NET-01] NAT Gatewayへのルートがない → インターネットアクセス不可
resource "azurerm_route_table" "private" {
  name                = "${var.project_name}-${var.environment}-private-rt"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # NAT Gatewayが存在しないため、デフォルトルートなし
  # コンテナはインターネットに到達できない

  tags = {
    Name = "${var.project_name}-${var.environment}-private-rt"
  }
}

resource "azurerm_subnet_route_table_association" "container" {
  subnet_id      = azurerm_subnet.container.id
  route_table_id = azurerm_route_table.private.id
}

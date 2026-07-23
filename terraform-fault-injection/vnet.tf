################################################################################
# VNet & ネットワーク構成
#
# 注入された障害:
# [FAULT-NET-01] NAT Gatewayなし - プライベートサブネットからインターネットアクセス不可
# [FAULT-NET-02] 単一AZのみにサブネット配置 - 可用性の欠如
# [FAULT-NET-03] サブネットのルートテーブル未関連付け
################################################################################

# VNet
resource "azurerm_virtual_network" "main" {
  name                = "${var.project_name}-vnet"
  address_space       = [var.vnet_cidr]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  tags = {
    Name = "${var.project_name}-vnet"
  }
}

################################################################################
# パブリックサブネット
# [FAULT-NET-02] 単一サブネットのみ - Application Gatewayは冗長性のため複数ゾーンが推奨だが1つしかない
################################################################################
resource "azurerm_subnet" "public_a" {
  name                 = "${var.project_name}-public-a"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

# [FAULT-NET-02] 2つ目のパブリックサブネットが存在しない
# 本来は以下が必要:
# resource "azurerm_subnet" "public_b" {
#   name                 = "${var.project_name}-public-b"
#   resource_group_name  = azurerm_resource_group.main.name
#   virtual_network_name = azurerm_virtual_network.main.name
#   address_prefixes     = ["10.0.2.0/24"]
# }

################################################################################
# プライベートサブネット
# [FAULT-NET-01] NAT Gatewayが存在しないため、コンテナがACRからイメージをPullできない
################################################################################
resource "azurerm_subnet" "private_a" {
  name                 = "${var.project_name}-private-a"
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

resource "azurerm_subnet" "private_b" {
  name                 = "${var.project_name}-private-b"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.11.0/24"]
}

################################################################################
# ルートテーブル
################################################################################

# パブリック用ルートテーブル
resource "azurerm_route_table" "public" {
  name                = "${var.project_name}-public-rt"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  route {
    name                   = "internet"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "Internet"
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# [FAULT-NET-03] パブリックサブネットへのルートテーブル関連付けが欠落
# 本来は以下が必要:
# resource "azurerm_subnet_route_table_association" "public_a" {
#   subnet_id      = azurerm_subnet.public_a.id
#   route_table_id = azurerm_route_table.public.id
# }
# → パブリックサブネットがデフォルトルートを使用し、想定通りの通信ができない

# プライベート用ルートテーブル
# [FAULT-NET-01] NAT Gatewayへのルートがない
resource "azurerm_route_table" "private" {
  name                = "${var.project_name}-private-rt"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # NAT Gatewayへのルートが存在しない
  # 本来は NAT Gateway を作成し、サブネットに関連付けるべき
  # resource "azurerm_nat_gateway" "main" { ... }
  # resource "azurerm_subnet_nat_gateway_association" "private_a" { ... }

  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

resource "azurerm_subnet_route_table_association" "private_a" {
  subnet_id      = azurerm_subnet.private_a.id
  route_table_id = azurerm_route_table.private.id
}

resource "azurerm_subnet_route_table_association" "private_b" {
  subnet_id      = azurerm_subnet.private_b.id
  route_table_id = azurerm_route_table.private.id
}

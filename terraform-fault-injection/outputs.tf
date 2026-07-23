################################################################################
# 出力定義
################################################################################

output "resource_group_name" {
  description = "Resource Group name"
  value       = azurerm_resource_group.main.name
}

output "vnet_id" {
  description = "VNet ID"
  value       = azurerm_virtual_network.main.id
}

output "appgw_public_ip" {
  description = "Application Gateway Public IP"
  value       = azurerm_public_ip.appgw.ip_address
}

output "appgw_id" {
  description = "Application Gateway ID"
  value       = azurerm_application_gateway.main.id
}

output "container_group_name" {
  description = "Container Group name"
  value       = azurerm_container_group.app.name
}

output "container_group_ip" {
  description = "Container Group private IP address"
  value       = azurerm_container_group.app.ip_address
}

output "postgresql_server_fqdn" {
  description = "PostgreSQL Flexible Server FQDN"
  value       = azurerm_postgresql_flexible_server.main.fqdn
}

output "postgresql_public_access" {
  description = "Whether PostgreSQL allows public access (should be restricted in production)"
  value       = "Public access enabled via firewall rule allowing 0.0.0.0-255.255.255.255"
}

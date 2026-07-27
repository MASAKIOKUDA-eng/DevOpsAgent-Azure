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
  description = "Application Gateway Public IP - use this to access the application"
  value       = azurerm_public_ip.appgw.ip_address
}

output "appgw_url" {
  description = "Application URL"
  value       = "http://${azurerm_public_ip.appgw.ip_address}"
}

output "container_group_name" {
  description = "Container Group name"
  value       = azurerm_container_group.app.name
}

output "postgresql_server_fqdn" {
  description = "PostgreSQL Flexible Server FQDN"
  value       = azurerm_postgresql_flexible_server.main.fqdn
}

output "key_vault_name" {
  description = "Key Vault name containing the DB password"
  value       = azurerm_key_vault.main.name
}

output "log_analytics_workspace_name" {
  description = "Log Analytics Workspace for container logs (not referenced by container group)"
  value       = azurerm_log_analytics_workspace.main.name
}

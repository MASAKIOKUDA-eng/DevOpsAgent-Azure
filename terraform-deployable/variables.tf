################################################################################
# 変数定義
################################################################################

variable "azure_region" {
  description = "Azure region"
  type        = string
  default     = "japaneast"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "webservice"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "vnet_cidr" {
  description = "CIDR block for the VNet"
  type        = string
  default     = "10.0.0.0/16"
}

variable "container_image" {
  description = "Container image URI for the application"
  type        = string
  default     = "nginx:latest"
}

variable "container_port" {
  description = "Port the container listens on"
  type        = number
  default     = 80
}

variable "health_check_path" {
  description = "Health check path for the application"
  type        = string
  default     = "/"
}

variable "container_cpu" {
  description = "CPU cores for container (0.5, 1, 2, 4)"
  type        = number
  default     = 0.5
}

variable "container_memory" {
  description = "Memory (GB) for container"
  type        = number
  default     = 1.0
}

variable "db_sku_name" {
  description = "PostgreSQL Flexible Server SKU"
  type        = string
  default     = "B_Standard_B1ms"
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "myapp"
}

variable "db_username" {
  description = "Database administrator username"
  type        = string
  default     = "appuser"
}

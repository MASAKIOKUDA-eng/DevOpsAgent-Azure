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
  default     = "fault-test"
}

variable "vnet_cidr" {
  description = "CIDR block for the VNet"
  type        = string
  default     = "10.0.0.0/16"
}

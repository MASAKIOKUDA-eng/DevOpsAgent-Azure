################################################################################
# Azure DevOps Agent 障害検知テスト - メイン設定
# 注意: このコードは意図的に障害を含んでいます
################################################################################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

# リソースグループ
resource "azurerm_resource_group" "main" {
  name     = "${var.project_name}-rg"
  location = var.azure_region

  tags = {
    Project     = "devops-agent-fault-test"
    Environment = "test"
    ManagedBy   = "terraform"
  }
}

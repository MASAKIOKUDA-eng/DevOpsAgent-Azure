################################################################################
# Azure シンプル Web サービス - デプロイ可能版
# Application Gateway + Azure Container Instances + PostgreSQL Flexible Server
################################################################################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "azurerm" {
  features {}

  # 共同作成者がサブスクリプションレベルの読み取り権限を持たない場合でも
  # terraform init/apply が成功するようにする
  skip_provider_registration = true
  resource_provider_registrations = "none"
}

# リソースグループ
resource "azurerm_resource_group" "main" {
  name     = "${var.project_name}-${var.environment}-rg"
  location = var.azure_region

  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

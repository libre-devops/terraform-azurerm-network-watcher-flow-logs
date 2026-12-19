provider "azurerm" {
  features {}

  resource_providers_to_register = [
    "Microsoft.Insights",
    "Microsoft.Network",
    "Microsoft.Storage",
    "Microsoft.OperationalInsights",
  ]
  storage_use_azuread = true
}

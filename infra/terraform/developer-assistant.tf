resource "azurerm_api_management" "developer" {
  count = var.enable_developer_assistant ? 1 : 0

  name                = local.api_management_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  publisher_name      = var.api_management_publisher_name
  publisher_email     = var.api_management_publisher_email
  sku_name            = var.api_management_sku_name
  tags                = local.standard_tags

  identity {
    type = "SystemAssigned"
  }

  protocols {
    enable_http2 = true
  }

  subscription_key_parameter_names {
    header = "api-key"
    query  = "subscription-key"
  }

  lifecycle {
    precondition {
      condition     = !var.enable_private_networking
      error_message = "The built-in APIM gateway is a public-endpoint pilot profile. For private enterprise mode, integrate the coding API with a centrally managed VNet-connected APIM instance."
    }
  }
}

resource "azurerm_role_assignment" "developer_gateway_openai_user" {
  count = var.enable_developer_assistant ? 1 : 0

  scope                            = azapi_resource.foundry.id
  role_definition_name             = "Cognitive Services OpenAI User"
  principal_id                     = azurerm_api_management.developer[0].identity[0].principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

resource "azurerm_api_management_product" "developer" {
  count = var.enable_developer_assistant ? 1 : 0

  product_id            = "developer-assistant"
  api_management_name   = azurerm_api_management.developer[0].name
  resource_group_name   = azurerm_resource_group.main.name
  display_name          = "Enterprise Developer Assistant"
  description           = "Controlled access to the Azure OpenAI Responses API for approved coding clients."
  subscription_required = true
  approval_required     = true
  published             = true
}

resource "azurerm_api_management_api" "coding" {
  count = var.enable_developer_assistant ? 1 : 0

  name                  = "azure-openai-coding"
  resource_group_name   = azurerm_resource_group.main.name
  api_management_name   = azurerm_api_management.developer[0].name
  revision              = "1"
  display_name          = "Azure OpenAI coding Responses API"
  path                  = "openai"
  protocols             = ["https"]
  service_url           = "https://${local.foundry_name}.openai.azure.com/openai"
  subscription_required = true
}

resource "azurerm_api_management_api_operation" "responses" {
  count = var.enable_developer_assistant ? 1 : 0

  operation_id        = "create-response"
  api_name            = azurerm_api_management_api.coding[0].name
  api_management_name = azurerm_api_management.developer[0].name
  resource_group_name = azurerm_resource_group.main.name
  display_name        = "Create model response"
  method              = "POST"
  url_template        = "/v1/responses"

  response {
    status_code = 200
    description = "Responses API payload or event stream."
  }
}

resource "azurerm_api_management_product_api" "developer_coding" {
  count = var.enable_developer_assistant ? 1 : 0

  api_name            = azurerm_api_management_api.coding[0].name
  product_id          = azurerm_api_management_product.developer[0].product_id
  api_management_name = azurerm_api_management.developer[0].name
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_api_management_api_policy" "coding" {
  count = var.enable_developer_assistant ? 1 : 0

  api_name            = azurerm_api_management_api.coding[0].name
  api_management_name = azurerm_api_management.developer[0].name
  resource_group_name = azurerm_resource_group.main.name

  xml_content = <<-XML
    <policies>
      <inbound>
        <base />
        <rate-limit-by-key calls="${var.developer_requests_per_minute}" renewal-period="60" counter-key="@(context.Subscription?.Id ?? context.Request.IpAddress)" />
        <quota-by-key calls="${var.developer_requests_per_month}" renewal-period="2592000" counter-key="@(context.Subscription?.Id ?? context.Request.IpAddress)" />
        <set-header name="api-key" exists-action="delete" />
        <authentication-managed-identity resource="https://cognitiveservices.azure.com" />
        <set-header name="x-enterprise-subscription-id" exists-action="override">
          <value>@(context.Subscription?.Id ?? "unknown")</value>
        </set-header>
      </inbound>
      <backend>
        <forward-request timeout="300" buffer-request-body="false" buffer-response="false" />
      </backend>
      <outbound>
        <base />
        <set-header name="x-enterprise-subscription-id" exists-action="delete" />
      </outbound>
      <on-error>
        <base />
      </on-error>
    </policies>
  XML

  depends_on = [azurerm_role_assignment.developer_gateway_openai_user]
}

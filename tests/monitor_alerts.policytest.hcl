policytest {
  targets = ["monitor_alerts.policy.hcl"]
}

locals {
  action_group = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-example/providers/Microsoft.Insights/actionGroups/ag-example"
}

# The module turns every rule on. It has no default action group, so the good mocks name one and the
# no_action_group mocks are what the module builds without it, where its own check warns as well.
resource "azurerm_monitor_metric_alert" "with_an_action_group" {
  attrs = {
    enabled = true
    action  = [{ action_group_id = local.action_group }]
  }
}

resource "azurerm_monitor_metric_alert" "no_action_group" {
  expect_failure = true
  attrs = {
    enabled = true
    action  = []
  }
}

resource "azurerm_monitor_metric_alert" "switched_off" {
  expect_failure = true
  attrs = {
    enabled = false
    action  = [{ action_group_id = local.action_group }]
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "with_an_action_group" {
  attrs = {
    enabled = true
    action  = [{ action_groups = [local.action_group] }]
  }
}

# The module always writes the action block, with an empty list when it has no action group.
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "no_action_group" {
  expect_failure = true
  attrs = {
    enabled = true
    action  = [{ action_groups = [] }]
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "action_groups_null" {
  expect_failure = true
  attrs = {
    enabled = true
    action  = [{ action_groups = null }]
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "no_action_block" {
  expect_failure = true
  attrs = {
    enabled = true
    action  = []
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "switched_off" {
  expect_failure = true
  attrs = {
    enabled = false
    action  = [{ action_groups = [local.action_group] }]
  }
}

resource "azurerm_monitor_activity_log_alert" "with_an_action_group" {
  attrs = {
    enabled = true
    action  = [{ action_group_id = local.action_group }]
  }
}

resource "azurerm_monitor_activity_log_alert" "no_action_group" {
  expect_failure = true
  attrs = {
    enabled = true
    action  = []
  }
}

resource "azurerm_monitor_activity_log_alert" "switched_off" {
  expect_failure = true
  attrs = {
    enabled = false
    action  = [{ action_group_id = local.action_group }]
  }
}

# What the module builds when only the required inputs are given.
resource "azurerm_monitor_smart_detector_alert_rule" "module_defaults" {
  attrs = {
    enabled = true
  }
}

resource "azurerm_monitor_smart_detector_alert_rule" "switched_off" {
  expect_failure = true
  attrs = {
    enabled = false
  }
}

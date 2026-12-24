# An alert rule has to be on, and has to tell somebody. In an HCP Terraform or Terraform Enterprise policy set these
# policies check every azurerm_monitor_metric_alert, azurerm_monitor_scheduled_query_rules_alert_v2,
# azurerm_monitor_activity_log_alert and azurerm_monitor_smart_detector_alert_rule in a plan, whoever wrote it.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_monitor_metric_alert" "rule_enabled" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.enabled == true
    error_message = "Set enabled to true, so that the rule can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance."
  }
}

resource_policy "azurerm_monitor_metric_alert" "rule_notifies_somebody" {
  enforcement_level = "advisory"

  enforce {
    condition     = core::length(attrs.action) > 0
    error_message = "Add an action block with an action_group_id (action_group_ids in the Libre DevOps module), or the rule fires without notifying anyone. Ignore this if an alert processing rule adds the action group, or if people only watch the portal."
  }
}

resource_policy "azurerm_monitor_scheduled_query_rules_alert_v2" "rule_enabled" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.enabled == true
    error_message = "Set enabled to true, so that the rule can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance."
  }
}

resource_policy "azurerm_monitor_scheduled_query_rules_alert_v2" "rule_notifies_somebody" {
  enforcement_level = "advisory"

  enforce {
    # An action block may be there with no action group in it.
    condition     = core::anytrue([for action in attrs.action : action.action_groups != null ? core::length(action.action_groups) > 0 : false])
    error_message = "Set action_groups in the action block (action_group_ids in the Libre DevOps module), or the rule fires without notifying anyone. Ignore this if an alert processing rule adds the action group, or if people only watch the portal."
  }
}

resource_policy "azurerm_monitor_activity_log_alert" "rule_enabled" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.enabled == true
    error_message = "Set enabled to true, so that the rule can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance."
  }
}

resource_policy "azurerm_monitor_activity_log_alert" "rule_notifies_somebody" {
  enforcement_level = "advisory"

  enforce {
    condition     = core::length(attrs.action) > 0
    error_message = "Add an action block with an action_group_id (action_group_ids in the Libre DevOps module), or the rule fires without notifying anyone. Ignore this if people only watch the portal, or if an alert processing rule adds the action group, which it cannot do for Service Health."
  }
}

# The provider requires the action group ids of this type, so only enabled is checked.
resource_policy "azurerm_monitor_smart_detector_alert_rule" "rule_enabled" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.enabled == true
    error_message = "Set enabled to true, so that the detector can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance."
  }
}

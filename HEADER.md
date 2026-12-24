<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Monitor Alerts

The Azure Monitor alert-rule family in one module: metric alerts, log search (KQL) alerts, smart
detector (anomaly) rules, and activity log alerts, keyed by descriptive names.

[![CI](https://github.com/libre-devops/terraform-azurerm-monitor-alerts/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-monitor-alerts/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-monitor-alerts?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-monitor-alerts/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-monitor-alerts)](./LICENSE)

---

## Overview

Alert rules are where monitoring becomes action, and the four rule families share one shape
(scopes, severity, action groups) while hiding four different resources with four sets of quirks.
The module folds them into sibling maps with the quirks handled:

- **Metric alerts** with all three criteria styles: static thresholds (with dimensions), dynamic
  machine-learned thresholds, and App Insights web test availability. Exactly one style per rule,
  validated at plan time.
- **Log search alerts** (scheduled query rules v2) with the full criteria surface: failing
  periods, dimensions, measured columns, an optional managed identity, and the two proven-live traps
  validated or documented: a non-Count aggregation REQUIRES `metric_measure_column` (validated),
  and Azure checks the KQL against the live workspace schema at create time, so rules created in
  the same apply as their target table need `skip_query_validation = true` (documented on the
  variable).
- **Smart detector rules**, the App Insights AI detectors (failure anomalies, performance
  degradation, exception volume, trace severity, memory leak), with the string `Sev0..Sev4`
  severity oddity validated so a numeric slip fails the plan, not the apply. Two proven-live
  facts documented on the variable: Azure auto-creates the failure anomalies rule per component
  and allows only one per resource (`ScopeInUse`), and the other detectors run on a daily
  cadence (`P1D`, the default here).
- **Activity log alerts** for control-plane, Service Health, and Resource Health events, with the
  category whitelist validated and `location = "global"` handled.

Rule names are the display surface of the alerts experience, so the maps are keyed by descriptive
names ("Application errors - Failed requests over threshold"), never terse identifiers. Rules
without action groups are legal but warn via a `check`: an alert nobody hears is worth seeing at
plan time. The resource group is passed by id and parsed.

## Usage

```hcl
locals {
  alert_scopes = {
    app_insights = module.app_insights.ids["appi-ldo-uks-prd-001"]
    workspace    = module.law.workspace_ids["log-ldo-uks-prd-001"]
  }
}

module "monitor_alerts" {
  source  = "libre-devops/monitor-alerts/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids["rg-ldo-uks-prd-001"]
  location          = "uksouth"
  tags              = module.tags.tags

  metric_alerts = {
    "Application errors - Failed requests over threshold" = {
      scopes           = [local.alert_scopes.app_insights]
      severity         = 1
      action_group_ids = [module.action_group.ids["ag-ldo-uks-prd-001"]]

      criteria = [{
        metric_namespace = "microsoft.insights/components"
        metric_name      = "requests/failed"
        aggregation      = "Count"
        operator         = "GreaterThan"
        threshold        = 10
      }]
    }
  }

  scheduled_query_alerts = {
    "Ingestion volume - Billable data over expected baseline" = {
      scopes           = [local.alert_scopes.workspace]
      severity         = 2
      action_group_ids = [module.action_group.ids["ag-ldo-uks-prd-001"]]

      criteria = {
        query                   = "Usage | where IsBillable == true | summarize IngestedGB = sum(Quantity) / 1000.0"
        operator                = "GreaterThan"
        threshold               = 50
        time_aggregation_method = "Total"
        metric_measure_column   = "IngestedGB"
      }
    }
  }
}
```

The `examples/minimal` stack is the smallest valid call (one self-contained activity log alert);
`examples/complete` exercises all four families, every criteria style, and the fan-out through a
real action group, App Insights component, web test, and Log Analytics workspace.

## Log search alert identity

A log search alert rule has no managed identity unless `identity` is set, unlike most libre-devops
modules, which give a resource a system-assigned identity by default. A rule with a managed
identity runs its query as that identity, so the identity needs a reader role (Log Analytics
Reader) on every workspace the query reads; without an identity the rule uses the permissions of
the last user or service principal that edited it
([Create or edit a log search alert rule](https://learn.microsoft.com/azure/azure-monitor/alerts/alerts-create-log-alert-rule)).
The module grants no roles, so a default identity would leave every rule unable to read its data.

Set `identity = { type = "SystemAssigned" }` (or `UserAssigned` with `identity_ids`) and grant the
role on the scopes yourself, for example with the libre-devops role-assignment module and the
`scheduled_query_alert_identities` output. A managed identity is required for a query that uses
Azure Resource Graph or Azure Data Explorer. azurerm takes one identity type on a rule, so
`"SystemAssigned, UserAssigned"` is refused.

## Upgrading from 5.0.x to 5.1.0

The log search alert identity takes the same input shape as every other libre-devops module. The
default does not change: a rule that leaves `identity` unset still has no identity, and the plan
shows no change to it.

- `identity.type` is now required when `identity` is set, so `identity = {}`, which meant
  SystemAssigned in 5.0.x, is now refused. To keep a rule's system-assigned identity, set:

  ```hcl
  identity = { type = "SystemAssigned" }
  ```

- `identity = { type = "None" }` is accepted and means no identity, the same as leaving it unset.
- `identity_ids` is now a list rather than a set; a set still converts without a change.
- 5.1.0 checks at plan time that `identity.type` is `None`, `SystemAssigned` or `UserAssigned`,
  and that `identity_ids` is set for `UserAssigned` and only then.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `rule_enabled` | `azurerm_monitor_metric_alert` | Set enabled to true, so that the rule can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance. |
| `rule_notifies_somebody` | `azurerm_monitor_metric_alert` | Add an action block with an `action_group_id` (`action_group_ids` in the Libre DevOps module), or the rule fires without notifying anyone. Ignore this if an alert processing rule adds the action group, or if people only watch the portal. |
| `rule_enabled` | `azurerm_monitor_scheduled_query_rules_alert_v2` | Set enabled to true, so that the rule can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance. |
| `rule_notifies_somebody` | `azurerm_monitor_scheduled_query_rules_alert_v2` | Set `action_groups` in the action block (`action_group_ids` in the Libre DevOps module), or the rule fires without notifying anyone. Ignore this if an alert processing rule adds the action group, or if people only watch the portal. |
| `rule_enabled` | `azurerm_monitor_activity_log_alert` | Set enabled to true, so that the rule can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance. |
| `rule_notifies_somebody` | `azurerm_monitor_activity_log_alert` | Add an action block with an `action_group_id` (`action_group_ids` in the Libre DevOps module), or the rule fires without notifying anyone. Ignore this if people only watch the portal, or if an alert processing rule adds the action group, which it cannot do for Service Health. |
| `rule_enabled` | `azurerm_monitor_smart_detector_alert_rule` | Set enabled to true, so that the detector can raise an alert. Ignore this while the rule is off on purpose, such as during maintenance. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

# Copyright 2023-2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Managed Network Services Agent Gateways for agentruntime targets.
# IMPORTANT: An AGENT_TO_ANYWHERE egress gateway enforces default-deny (HTTP 498)
# until a google_network_security_authz_policy (ALLOW, DENY, or CUSTOM; omit
# target.load_balancing_scheme) is attached outside this module (for example in
# infra/blueprints/reference or a landing-zone security configuration).
# Stages that supply a bring-your-own gateway via stages[*].ingress_agent_gateway_id /
# egress_agent_gateway_id (or stages[*].deploy_parameters["customTarget/*AgentGateway"])
# reuse that gateway instead of creating a duplicate managed gateway.

locals {
  agent_gateway_region = coalesce(var.agent_gateway_location, var.deploy_region)

  stage_has_byo_ingress_gateway = {
    for stage_key, stg in var.stages : stage_key => (
      stg.ingress_agent_gateway_id != null
      || try(coalesce(lookup(coalesce(stg.deploy_parameters, {}), "customTarget/ingressAgentGateway", null)), "") != ""
    )
  }

  stage_has_byo_egress_gateway = {
    for stage_key, stg in var.stages : stage_key => (
      stg.egress_agent_gateway_id != null
      || try(coalesce(lookup(coalesce(stg.deploy_parameters, {}), "customTarget/egressAgentGateway", null)), "") != ""
    )
  }

  agent_gateway_ingress_managed_stages = var.agent_gateway_enabled && local.has_agentruntime_apps ? {
    for stage_key, stg in var.stages : stage_key => stg
    if !local.stage_has_byo_ingress_gateway[stage_key]
  } : {}

  agent_gateway_egress_managed_stages = var.agent_gateway_enabled && var.agent_gateway_enable_egress && local.has_agentruntime_apps ? {
    for stage_key, stg in var.stages : stage_key => stg
    if !local.stage_has_byo_egress_gateway[stage_key]
  } : {}

  stage_has_agent_gateway = {
    for stage_key, _ in var.stages : stage_key => (
      local.stage_has_byo_ingress_gateway[stage_key]
      || local.stage_has_byo_egress_gateway[stage_key]
      || (var.agent_gateway_enabled && local.has_agentruntime_apps)
    )
  }

  agent_gateway_iam_projects = local.has_agentruntime_apps ? toset([
    for stage_key, _ in var.stages : local.stage_runtime_projects[stage_key]
    if local.stage_has_agent_gateway[stage_key]
  ]) : toset([])
}

resource "google_network_services_agent_gateway" "ingress" {
  for_each = local.agent_gateway_ingress_managed_stages
  provider = google-beta

  project     = local.stage_runtime_projects[each.key]
  location    = local.agent_gateway_region
  name        = "${local.prefix}agent-gw-ingress-${each.key}"
  description = "Terraform-managed Ingress Agent Gateway (CLIENT_TO_AGENT) for stage ${each.key}."

  google_managed {
    governed_access_path = "CLIENT_TO_AGENT"
  }

  labels = local.common_labels

  lifecycle {
    ignore_changes = [
      labels,
    ]
  }

  depends_on = [
    module.project_services,
  ]
}

resource "google_network_services_agent_gateway" "egress" {
  for_each = local.agent_gateway_egress_managed_stages
  provider = google-beta

  project     = local.stage_runtime_projects[each.key]
  location    = local.agent_gateway_region
  name        = "${local.prefix}agent-gw-egress-${each.key}"
  description = "Terraform-managed Egress Agent Gateway (AGENT_TO_ANYWHERE) for stage ${each.key}."

  google_managed {
    governed_access_path = "AGENT_TO_ANYWHERE"
  }

  registries = length(var.agent_gateway_registries) > 0 ? var.agent_gateway_registries : null
  labels     = local.common_labels

  lifecycle {
    ignore_changes = [
      labels,
    ]
  }

  depends_on = [
    module.project_services,
  ]
}

# For cross-project BYO gateways hosted outside the stage runtime project, grant
# roles/networkservices.viewer on the gateway's host project separately.
resource "google_project_iam_member" "aiplatform_networkservices_viewer" {
  for_each = local.agent_gateway_iam_projects

  project = each.value
  role    = "roles/networkservices.viewer"
  member  = google_project_service_identity.aiplatform[each.key].member
}

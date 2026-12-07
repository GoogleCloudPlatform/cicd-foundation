# Copyright 2023-2025 Google LLC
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
# IMPORTANT: An AGENT_TO_ANYWHERE egress gateway enforces default-deny (HTTP 498) until a
# google_network_security_authz_policy (with DRY_RUN or ALLOW rules) is attached.

locals {
  agent_gateway_stages = var.agent_gateway_enabled && local.has_agentruntime_apps ? var.stages : {}
  agent_gateway_region = coalesce(var.agent_gateway_location, var.deploy_region)
  agent_gateway_projects = toset([
    for _, stg in local.agent_gateway_stages :
    coalesce(stg.runtime_project_id, stg.project_id, local.build_project_id)
  ])
}

resource "google_network_services_agent_gateway" "ingress" {
  for_each = local.agent_gateway_stages
  provider = google-beta

  project     = coalesce(each.value.runtime_project_id, each.value.project_id, local.build_project_id)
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
  for_each = var.agent_gateway_enable_egress ? local.agent_gateway_stages : {}
  provider = google-beta

  project     = coalesce(each.value.runtime_project_id, each.value.project_id, local.build_project_id)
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

resource "google_project_service_identity" "aiplatform" {
  for_each = local.agent_gateway_projects
  provider = google-beta

  project = each.value
  service = "aiplatform.googleapis.com"
}

resource "google_project_iam_member" "aiplatform_networkservices_viewer" {
  for_each = local.agent_gateway_projects

  project = each.value
  role    = "roles/networkservices.viewer"
  member  = google_project_service_identity.aiplatform[each.key].member
}

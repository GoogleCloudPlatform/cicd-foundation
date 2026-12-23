# Copyright 2026 Google LLC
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

# Vertex AI Agent Engine (agentruntime) SPIFFE Agent Identity baseline IAM.
# Individual per-agent SPIFFE principals are minted by Vertex AI when a Reasoning
# Engine is created with identity_type = "AGENT_IDENTITY". This file grants only
# minimal baseline runtime roles per distinct stage runtime project via
# principalSet://; app-specific data and tool IAM remains out of scope.

locals {
  agentruntime_projects = local.has_agentruntime_apps ? toset(values(local.stage_runtime_projects)) : toset([])

  agent_identity_projects = var.agent_identity_enabled ? local.agentruntime_projects : toset([])

  agent_identity_org_ids = {
    for project_id in local.agent_identity_projects :
    project_id => try(
      coalesce(var.agent_identity_org_id, data.google_project.agentruntime_runtime[project_id].org_id),
      "",
    )
  }

  agent_identity_principal_sets = {
    for project_id in local.agent_identity_projects :
    project_id => "principalSet://agents.global.org-${local.agent_identity_org_ids[project_id]}.system.id.goog/attribute.platformContainer/aiplatform/projects/${data.google_project.agentruntime_runtime[project_id].number}"
    if local.agent_identity_org_ids[project_id] != ""
  }

  agent_identity_baseline_iam = {
    for pair in flatten([
      for project_id in local.agent_identity_projects : [
        for role in distinct(var.agent_identity_baseline_roles) : {
          project_id = project_id
          role       = role
        }
      ]
    ]) : "${pair.project_id}:${pair.role}" => pair
  }
}

data "google_project" "agentruntime_runtime" {
  for_each = local.agentruntime_projects

  project_id = each.value

  depends_on = [
    module.project_services,
  ]
}

resource "google_project_service_identity" "aiplatform" {
  for_each = local.agentruntime_projects
  provider = google-beta

  project = each.value
  service = "aiplatform.googleapis.com"

  depends_on = [
    module.project_services,
  ]
}

resource "google_project_iam_member" "agent_identity_baseline_roles" {
  for_each = local.agent_identity_baseline_iam

  project = each.value.project_id
  role    = each.value.role
  member  = "principalSet://agents.global.org-${local.agent_identity_org_ids[each.value.project_id]}.system.id.goog/attribute.platformContainer/aiplatform/projects/${data.google_project.agentruntime_runtime[each.value.project_id].number}"

  lifecycle {
    precondition {
      condition     = local.agent_identity_org_ids[each.value.project_id] != ""
      error_message = "Unable to resolve Google Cloud Organization ID for runtime project \"${each.value.project_id}\". Set `agent_identity_org_id` explicitly (required for folder-nested projects) or set `agent_identity_enabled = false`."
    }
  }

  depends_on = [
    google_project_service_identity.aiplatform,
    module.project_services,
  ]
}

# Baseline Cloud Telemetry OTLP write permission for the Vertex AI Reasoning Engine
# Service Agent in each stage runtime project.
resource "google_project_iam_member" "reasoning_engine_telemetry_writer" {
  for_each = local.agentruntime_projects

  project = each.value
  role    = "roles/telemetry.writer"
  member  = "serviceAccount:service-${data.google_project.agentruntime_runtime[each.value].number}@gcp-sa-aiplatform-re.iam.gserviceaccount.com"

  depends_on = [
    google_project_service_identity.aiplatform,
    module.project_services,
  ]
}

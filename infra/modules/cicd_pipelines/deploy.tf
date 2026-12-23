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

locals {
  cloud_deploy_runtime_roles = distinct(concat(
    length([for _, c in var.apps : c if try(c.runtime, "") == "gke"]) > 0 ? [
      "roles/container.developer",
    ] : [],
    length([for _, c in var.apps : c if try(c.runtime, "") == "cloudrun"]) > 0 ? [
      "roles/iam.serviceAccountUser",
      "roles/run.developer",
    ] : [],
    local.has_agentruntime_apps ? concat([
      "roles/aiplatform.user",
      "roles/artifactregistry.admin",
      "roles/iam.serviceAccountUser",
      "roles/storage.admin",
      ], var.agentruntime_enable_cloud_run_ui ? [
      "roles/iap.admin",
      "roles/run.admin",
    ] : []) : [],
  ))

  cloud_deploy_runtime_iam = length(local.cloud_deploy_apps) > 0 ? {
    for pair in flatten([
      for stage_key, stage_value in var.stages : [
        for role in distinct(concat(
          local.cloud_deploy_runtime_roles,
          local.has_agentruntime_apps && local.stage_has_agent_gateway[stage_key] ? ["roles/networkservices.viewer"] : [],
          )) : {
          stage_key = stage_key
          role      = role
        }
      ]
    ]) : "${pair.stage_key}:${pair.role}" => pair
  } : {}

  default_stage_ranks = {
    dev     = 10
    test    = 20
    staging = 25
    prod    = 30
  }

  ordered_stage_keys = [
    for item in sort([
      for k, v in var.stages :
      format("%012d:%s", floor(coalesce(v.order, lookup(local.default_stage_ranks, k, 1000))) + 100000000, k)
    ]) : replace(item, "/^[^:]+:/", "")
  ]
}

module "service_account_cloud_deploy" {
  for_each = length(local.cloud_deploy_apps) > 0 ? var.stages : {}

  source = "github.com/GoogleCloudPlatform/cloud-foundation-fabric//modules/iam-service-account?ref=v45.0.0"

  project_id   = coalesce(each.value.project_id, var.project_id)
  name         = "${local.prefix}${var.service_account_cloud_deploy_name}-${each.key}"
  display_name = "Cloud Deploy Service Account"
  description  = "Terraform-managed."
  iam_project_roles = {
    # cf. https://cloud.google.com/deploy/docs/cloud-deploy-service-account#execution_service_account
    (data.google_project.project.project_id) : [
      "roles/artifactregistry.writer",
      "roles/cloudbuild.builds.editor",
      "roles/clouddeploy.jobRunner",
      "roles/clouddeploy.releaser",
      "roles/logging.logWriter",
      "roles/storage.objectUser",
    ]
  }
  # cf. https://cloud.google.com/deploy/docs/cloud-deploy-service-account#using_service_accounts_from_a_different_project
  iam = {
    "roles/iam.serviceAccountUser" = [
      # ad 4)
      module.service_account_cloud_build.iam_email,
      # ad 2)
      "serviceAccount:service-${data.google_project.project.number}@gcp-sa-clouddeploy.iam.gserviceaccount.com",
    ],
    "roles/iam.serviceAccountTokenCreator" = [
      # ad 3)
      "serviceAccount:service-${data.google_project.project.number}@gcp-sa-cloudbuild.iam.gserviceaccount.com",
    ],
  }
}

resource "google_project_iam_member" "cloud_deploy_runtime" {
  for_each = local.cloud_deploy_runtime_iam

  project = coalesce(
    var.stages[each.value.stage_key].runtime_project_id,
    var.stages[each.value.stage_key].project_id,
    local.build_project_id,
  )
  role   = each.value.role
  member = module.service_account_cloud_deploy[each.value.stage_key].iam_email
}

resource "google_clouddeploy_target" "cluster" {
  for_each = length(local.cloud_deploy_apps) > 0 ? { for key, value in var.stages : key => value if value.gke_cluster != null } : {}

  project     = local.build_project_id
  name        = "${local.prefix}cluster-${each.key}"
  location    = var.deploy_region
  description = "Terraform-managed."
  gke {
    cluster     = each.value.gke_cluster
    internal_ip = coalesce(each.value.gke_internal_ip, false)
  }
  require_approval = each.value.require_approval
  execution_configs {
    worker_pool = try(google_cloudbuild_worker_pool.pool[each.key].id, null)
    usages = [
      "RENDER",
      "DEPLOY",
    ]
    service_account = module.service_account_cloud_deploy[each.key].email
  }
  labels = local.common_labels

  lifecycle {
    ignore_changes = [
      labels,
    ]
  }
}

resource "google_clouddeploy_target" "run" {
  for_each = length(local.cloud_deploy_apps) > 0 ? { for key, value in var.stages : key => value if value.cloud_run_region != null } : {}

  project     = local.build_project_id
  name        = "${local.prefix}run-${each.key}"
  location    = var.deploy_region
  description = "Terraform-managed."
  run {
    location = each.value.cloud_run_region
  }
  require_approval = each.value.require_approval
  execution_configs {
    worker_pool = try(google_cloudbuild_worker_pool.pool[each.key].id, null)
    usages = [
      "RENDER",
      "DEPLOY",
    ]
    service_account = module.service_account_cloud_deploy[each.key].email
  }
  labels = local.common_labels

  lifecycle {
    ignore_changes = [
      labels,
    ]
  }
}

resource "google_clouddeploy_custom_target_type" "agentruntime" {
  count    = length([for _, c in var.apps : c if try(c.runtime, "") == "agentruntime"]) > 0 ? 1 : 0
  project  = local.build_project_id
  location = var.deploy_region
  name     = "${local.prefix}agentruntime"

  custom_actions {
    render_action = "render-agentruntime"
    deploy_action = "deploy-agentruntime"
  }
}

resource "google_clouddeploy_target" "agentruntime" {
  for_each = length(local.cloud_deploy_apps) > 0 ? {
    for key, value in var.stages : key => value
    if length([for _, c in var.apps : c if try(c.runtime, "") == "agentruntime"]) > 0
  } : {}

  project          = local.build_project_id
  name             = "${local.prefix}agentruntime-${each.key}"
  location         = var.deploy_region
  description      = "Terraform-managed."
  require_approval = each.value.require_approval
  execution_configs {
    worker_pool = try(google_cloudbuild_worker_pool.pool[each.key].id, null)
    usages = [
      "RENDER",
      "DEPLOY",
    ]
    service_account = module.service_account_cloud_deploy[each.key].email
  }

  custom_target {
    custom_target_type = google_clouddeploy_custom_target_type.agentruntime[0].id
  }

  deploy_parameters = merge(
    {
      "customTarget/agentIdentityEnabled" = tostring(var.agent_identity_enabled || local.stage_has_agent_gateway[each.key])
      "customTarget/runtimeProjectId"     = local.stage_runtime_projects[each.key]
    },
    contains(keys(local.agent_gateway_ingress_managed_stages), each.key) ? {
      "customTarget/ingressAgentGateway" = google_network_services_agent_gateway.ingress[each.key].id
    } : {},
    contains(keys(local.agent_gateway_egress_managed_stages), each.key) ? {
      "customTarget/egressAgentGateway" = google_network_services_agent_gateway.egress[each.key].id
    } : {},
    {
      for k, v in coalesce(each.value.deploy_parameters, {}) : k => v
      if !(contains(["customTarget/ingressAgentGateway", "customTarget/egressAgentGateway"], k) && try(trimspace(v), "") == "")
    },
    each.value.ingress_agent_gateway_id != null ? {
      "customTarget/ingressAgentGateway" = each.value.ingress_agent_gateway_id
    } : {},
    each.value.egress_agent_gateway_id != null ? {
      "customTarget/egressAgentGateway" = each.value.egress_agent_gateway_id
    } : {},
  )

  labels = local.common_labels

  lifecycle {
    ignore_changes = [
      labels,
    ]
    precondition {
      condition = !local.stage_has_agent_gateway[each.key] || !contains(
        ["0", "false", "no"],
        lower(trimspace(try(coalesce(each.value.deploy_parameters["customTarget/agentIdentityEnabled"]), ""))),
      )
      error_message = "Stage \"${each.key}\" configures an Agent Gateway, which requires AGENT_IDENTITY. Remove customTarget/agentIdentityEnabled = \"false\" (or \"0\"/\"no\") from stages[\"${each.key}\"].deploy_parameters."
    }
  }
}

resource "google_project_service_identity" "iap" {
  for_each = var.agentruntime_enable_cloud_run_ui ? local.agentruntime_projects : toset([])
  provider = google-beta

  project = each.value
  service = "iap.googleapis.com"

  depends_on = [
    module.project_services,
  ]
}

resource "google_clouddeploy_delivery_pipeline" "continuous_delivery" {
  for_each = local.cloud_deploy_apps

  project     = local.build_project_id
  location    = var.deploy_region
  name        = "${local.prefix}${each.key}"
  description = "Terraform-managed."
  serial_pipeline {
    dynamic "stages" {
      for_each = local.ordered_stage_keys

      content {
        profiles  = [stages.value]
        target_id = each.value.runtime == "gke" ? google_clouddeploy_target.cluster[stages.value].name : (each.value.runtime == "agentruntime" ? google_clouddeploy_target.agentruntime[stages.value].name : google_clouddeploy_target.run[stages.value].name)
        dynamic "deploy_parameters" {
          for_each = length(lookup(coalesce(each.value.stages, {}), stages.value, {})) > 0 ? [1] : []

          content {
            values = merge(
              { "ENV" = stages.value },
              lookup(coalesce(each.value.stages, {}), stages.value, {}),
            )
          }
        }
        dynamic "strategy" {
          for_each = var.stages[stages.value].canary_percentages != null && each.value.runtime == "gke" ? [0] : []

          content {
            canary {
              runtime_config {
                kubernetes {
                  gateway_service_mesh {
                    deployment             = each.key
                    http_route             = each.key
                    route_update_wait_time = "${var.canary_route_update_wait_time_seconds}s"
                    service                = each.key
                  }
                }
              }
              canary_deployment {
                percentages = var.stages[stages.value].canary_percentages
                verify      = coalesce(var.stages[stages.value].canary_verify, false)
              }
            }
          }
        }
      }
    }
  }
  labels = local.common_labels

  lifecycle {
    ignore_changes = [
      labels,
    ]
  }
}

resource "google_clouddeploy_automation" "promote-release" {
  for_each = local.cloud_deploy_apps

  name              = "${local.prefix}${each.key}"
  project           = google_clouddeploy_delivery_pipeline.continuous_delivery[each.key].project
  location          = google_clouddeploy_delivery_pipeline.continuous_delivery[each.key].location
  delivery_pipeline = google_clouddeploy_delivery_pipeline.continuous_delivery[each.key].name
  description       = "Terraform-managed."
  service_account   = module.service_account_cloud_build.email
  selector {
    targets {
      id = "*"
    }
  }
  suspended = false
  rules {
    promote_release_rule {
      id = "promote-release"
    }
  }
  labels = local.common_labels

  lifecycle {
    ignore_changes = [
      labels,
    ]
  }
}

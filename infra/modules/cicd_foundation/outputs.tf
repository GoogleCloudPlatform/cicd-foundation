# Copyright 2024-2026 Google LLC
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

# go/keep-sorted start block=yes newline_separated=yes
output "agent_gateway_egress_ids" {
  description = "Map of module-managed Egress Agent Gateway (AGENT_TO_ANYWHERE) resource IDs keyed by stage name (excludes stages using a BYO override)."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].agent_gateway_egress_ids : {}
}

output "agent_gateway_ingress_ids" {
  description = "Map of module-managed Ingress Agent Gateway (CLIENT_TO_AGENT) resource IDs keyed by stage name (excludes stages using a BYO override)."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].agent_gateway_ingress_ids : {}
}

output "agent_identity_principal_sets" {
  description = "Map of Vertex AI Agent Engine SPIFFE principalSet:// identifiers keyed by stage runtime project ID (populated when agent_identity_enabled is true and at least one app uses runtime \"agentruntime\")."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].agent_identity_principal_sets : {}
}

output "binary_authorization_attestor_id" {
  description = "The ID of the created Binary Authorization Attestor."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].binary_authorization_attestor_id : null
}

output "binary_authorization_policy_ids" {
  description = "A map of Binary Authorization Policy IDs, keyed by GCP project ID."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].binary_authorization_policy_ids : {}
}

output "cloud_build_trigger_github_connection_needed" {
  description = "Instructions to connect GitHub repository if using GitHub source."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].cloud_build_trigger_github_connection_needed : null
}

output "cloud_build_trigger_ids" {
  description = "The full resource IDs of the Cloud Build triggers."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].cloud_build_trigger_id : {}
}

output "cloud_build_trigger_trigger_ids" {
  description = "The unique short IDs of the Cloud Build triggers."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].cloud_build_trigger_trigger_id : {}
}

output "cloud_deploy_service_account_emails" {
  description = "A map of Cloud Deploy execution service account emails, keyed by stage name."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].cloud_deploy_service_account_emails : {}
}

output "cws_clusters" {
  description = "A map of Cloud Workstation clusters, with their IDs and other attributes."
  value       = module.workstations.cws_clusters
}

output "cws_service_account_email" {
  description = "The email address of the Cloud Workstations Service Account."
  value       = module.workstations.cws_service_account_email
}

output "secure_source_manager_app_repositories" {
  description = "Map of per-app Secure Source Manager repositories created for apps declaring an `ssm` block."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].secure_source_manager_app_repositories : {}
}

output "secure_source_manager_instance_git_http" {
  description = "The Git HTTP URI of the created Secure Source Manager instance."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].secure_source_manager_instance_git_http : null
}

output "secure_source_manager_instance_git_ssh" {
  description = "The Git SSH URI of the created Secure Source Manager instance."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].secure_source_manager_instance_git_ssh : null
}

output "secure_source_manager_instance_html" {
  description = "The HTML hostname of the created Secure Source Manager instance."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].secure_source_manager_instance_html : null
}

output "secure_source_manager_repository_git_html" {
  description = "The Git HTML URI of the created Secure Source Manager repository."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].secure_source_manager_repository_git_html : null
}

output "secure_source_manager_repository_git_https" {
  description = "The Git HTTP URI of the created Secure Source Manager repository."
  value       = length(local.all_apps) > 0 ? module.cicd_pipelines[0].secure_source_manager_repository_git_https : null
}
# go/keep-sorted end

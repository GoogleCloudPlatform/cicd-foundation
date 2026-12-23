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

# go/keep-sorted start block=yes newline_separated=yes
output "agent_gateway_egress_ids" {
  description = "Map of module-managed Egress Agent Gateway (AGENT_TO_ANYWHERE) resource IDs keyed by spoke environment name."
  value       = module.cicd_foundation.agent_gateway_egress_ids
}

output "agent_gateway_ingress_ids" {
  description = "Map of module-managed Ingress Agent Gateway (CLIENT_TO_AGENT) resource IDs keyed by spoke environment name."
  value       = module.cicd_foundation.agent_gateway_ingress_ids
}

output "agent_identity_principal_sets" {
  description = "Map of Vertex AI Agent Engine SPIFFE principalSet:// identifiers keyed by spoke runtime project ID."
  value       = module.cicd_foundation.agent_identity_principal_sets
}

output "cloud_build_trigger_github_connection_needed" {
  description = "Instructions to connect GitHub repository if using GitHub source."
  value       = module.cicd_foundation.cloud_build_trigger_github_connection_needed
}

output "cloud_build_trigger_ids" {
  description = "The full resource IDs of the Cloud Build triggers."
  value       = module.cicd_foundation.cloud_build_trigger_ids
}

output "cloud_build_trigger_trigger_ids" {
  description = "The unique short IDs of the Cloud Build triggers."
  value       = module.cicd_foundation.cloud_build_trigger_trigger_ids
}

output "cluster_ids" {
  description = "Map of spoke environment names to fully-qualified GKE cluster IDs."
  value       = { for k, v in module.cluster : k => v.id }
}

output "cws_clusters" {
  description = "A map of Cloud Workstation clusters, with their IDs and other attributes."
  value       = module.cicd_foundation.cws_clusters
}

output "cws_service_account_email" {
  description = "The email address of the Cloud Workstations Service Account."
  value       = module.cicd_foundation.cws_service_account_email
}

output "secure_source_manager_instance_git_http" {
  description = "The Git HTTP URI of the created Secure Source Manager instance."
  value       = module.cicd_foundation.secure_source_manager_instance_git_http
}

output "secure_source_manager_instance_git_ssh" {
  description = "The Git SSH URI of the created Secure Source Manager instance."
  value       = module.cicd_foundation.secure_source_manager_instance_git_ssh
}

output "secure_source_manager_instance_html" {
  description = "The HTML hostname of the created Secure Source Manager instance."
  value       = module.cicd_foundation.secure_source_manager_instance_html
}

output "secure_source_manager_repository_git_html" {
  description = "The Git HTML URI of the created Secure Source Manager repository."
  value       = module.cicd_foundation.secure_source_manager_repository_git_html
}

output "secure_source_manager_repository_git_https" {
  description = "The Git HTTP URI of the created Secure Source Manager repository."
  value       = module.cicd_foundation.secure_source_manager_repository_git_https
}

output "vpc_hub_self_link" {
  description = "The URI of the hub VPC network."
  value       = module.vpc_hub.self_link
}

output "vpc_spoke_self_links" {
  description = "Map of spoke environment names to VPC network self links."
  value       = { for k, v in module.vpc_spoke : k => v.self_link }
}
# go/keep-sorted end

variable "kubernetes_host" {
  description = "EKS API endpoint Vault uses to validate ServiceAccount tokens."
  type        = string
}

variable "kubernetes_ca_cert" {
  description = "PEM CA certificate of the EKS cluster."
  type        = string
}

variable "gitlab_url" {
  type    = string
  default = "https://gitlab.com"
}

variable "gitlab_project_path" {
  description = "Only pipelines from this project may log in, e.g. platform/app."
  type        = string
}

variable "okta_discovery_url" {
  description = "Okta OIDC issuer, e.g. https://example.okta.com/oauth2/default."
  type        = string
}

variable "okta_client_id" {
  type = string
}

variable "okta_client_secret" {
  type      = string
  sensitive = true
}

variable "db_connection_url" {
  description = "postgresql://{{username}}:{{password}}@host:5432/app"
  type        = string
}

variable "db_admin_username" {
  type = string
}

variable "db_admin_password" {
  type      = string
  sensitive = true
}

variable "ci_deploy_role_arn" {
  description = "IAM role Vault's AWS engine assumes for CI deploy credentials."
  type        = string
}

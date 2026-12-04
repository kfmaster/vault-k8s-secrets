# ---------- Audit ----------
resource "vault_audit" "file" {
  type = "file"
  options = {
    file_path = "/vault/audit/audit.log"
  }
}

# ---------- Policies ----------
resource "vault_policy" "this" {
  for_each = fileset("${path.module}/../../policies", "*.hcl")
  name     = trimsuffix(each.value, ".hcl")
  policy   = file("${path.module}/../../policies/${each.value}")
}

# ---------- Static secrets: KV v2 (versioned) ----------
resource "vault_mount" "kv" {
  path        = "secret"
  type        = "kv"
  options     = { version = "2" }
  description = "Versioned static secrets"
}

# ---------- Kubernetes auth: pods log in with their ServiceAccount token ----------
resource "vault_auth_backend" "kubernetes" {
  type = "kubernetes"
}

resource "vault_kubernetes_auth_backend_config" "eks" {
  backend            = vault_auth_backend.kubernetes.path
  kubernetes_host    = var.kubernetes_host
  kubernetes_ca_cert = var.kubernetes_ca_cert
}

resource "vault_kubernetes_auth_backend_role" "demo_app" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "demo-app"
  bound_service_account_names      = ["demo-app"]
  bound_service_account_namespaces = ["demo-dev", "demo-prod"]
  token_policies                   = ["app-readonly"]
  token_ttl                        = 3600
  audience                         = "vault"
}

resource "vault_kubernetes_auth_backend_role" "external_secrets" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "external-secrets"
  bound_service_account_names      = ["external-secrets"]
  bound_service_account_namespaces = ["external-secrets"]
  token_policies                   = ["app-readonly"]
  token_ttl                        = 900
  audience                         = "vault"
}

# ---------- GitLab CI: JWT auth from id_tokens (no stored Vault token) ----------
resource "vault_jwt_auth_backend" "gitlab" {
  path               = "jwt-gitlab"
  type               = "jwt"
  oidc_discovery_url = var.gitlab_url
  bound_issuer       = var.gitlab_url
}

resource "vault_jwt_auth_backend_role" "ci_deploy" {
  backend           = vault_jwt_auth_backend.gitlab.path
  role_name         = "ci-deploy"
  role_type         = "jwt"
  user_claim        = "user_email"
  bound_audiences   = ["vault"]
  bound_claims_type = "glob"
  bound_claims = {
    project_path  = var.gitlab_project_path
    ref           = "main"
    ref_type      = "branch"
    ref_protected = "true"
  }
  token_policies = ["ci-deploy"]
  token_ttl      = 900
}

# ---------- Humans: Okta OIDC SSO ----------
resource "vault_jwt_auth_backend" "okta" {
  path               = "oidc"
  type               = "oidc"
  oidc_discovery_url = var.okta_discovery_url
  oidc_client_id     = var.okta_client_id
  oidc_client_secret = var.okta_client_secret
  default_role       = "platform"
}

resource "vault_jwt_auth_backend_role" "platform" {
  backend        = vault_jwt_auth_backend.okta.path
  role_name      = "platform"
  role_type      = "oidc"
  user_claim     = "email"
  groups_claim   = "groups"
  bound_claims   = { groups = "platform-admins" }
  oidc_scopes    = ["openid", "profile", "email", "groups"]
  token_policies = ["platform-admin"]
  token_ttl      = 28800
  allowed_redirect_uris = [
    "https://vault.example.com/ui/vault/auth/oidc/oidc/callback",
    "http://localhost:8250/oidc/callback",
  ]
}

# ---------- Dynamic database credentials ----------
resource "vault_database_secrets_mount" "db" {
  path = "database"

  postgresql {
    name              = "app-postgres"
    connection_url    = var.db_connection_url
    username          = var.db_admin_username
    password          = var.db_admin_password
    allowed_roles     = ["demo-app"]
    verify_connection = true
  }
}

resource "vault_database_secret_backend_role" "demo_app" {
  backend = vault_database_secrets_mount.db.path
  name    = "demo-app"
  db_name = "app-postgres"
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';",
    "GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO \"{{name}}\";",
  ]
  default_ttl = 3600 # credentials expire and are revoked automatically
  max_ttl     = 86400
}

# ---------- Dynamic AWS credentials for CI ----------
resource "vault_aws_secret_backend" "aws" {
  path                      = "aws"
  default_lease_ttl_seconds = 900
  max_lease_ttl_seconds     = 3600
  # Vault's own AWS identity comes from its IRSA role; no access keys here
}

resource "vault_aws_secret_backend_role" "ci_deploy" {
  backend         = vault_aws_secret_backend.aws.path
  name            = "ci-deploy"
  credential_type = "assumed_role"
  role_arns       = [var.ci_deploy_role_arn]
}

# Least privilege for the demo app: read its own KV path and get
# short-lived database credentials. Everything else is denied by default.
path "secret/data/apps/demo/*" {
  capabilities = ["read"]
}

path "database/creds/demo-app" {
  capabilities = ["read"]
}

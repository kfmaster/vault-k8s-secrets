# GitLab CI deploy jobs: read deploy-time secrets, request short-lived AWS credentials.
path "secret/data/ci/*" {
  capabilities = ["read"]
}

path "aws/creds/ci-deploy" {
  capabilities = ["read"]
}

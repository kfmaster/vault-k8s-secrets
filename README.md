# vault-k8s-secrets

Secrets management for Kubernetes on AWS with **HashiCorp Vault**: a 3-node HA Vault on EKS with **AWS KMS auto-unseal**, Vault itself configured as code with **Terraform**, and three consumers that never hold long-lived credentials: pods (Kubernetes auth), **GitLab CI** (JWT auth) and engineers (Okta OIDC).

```mermaid
flowchart LR
  subgraph eks["EKS cluster"]
    vault["Vault HA (Raft, 3 pods across AZs)<br/>TLS, audit log"]
    eso["External Secrets Operator"] -->|"k8s auth"| vault
    eso --> ksecret["K8s Secret<br/>demo-app-config"]
    pod["demo-app pod"] --> ksecret
    agent["Vault Agent sidecar"] -->|"k8s auth"| vault
    agent -->|"db.env (1h lease)"| pod
  end
  kms[("AWS KMS<br/>alias/vault-unseal")] <-->|"auto-unseal via IRSA"| vault
  ci["GitLab CI job<br/>id_token"] -->|"JWT auth"| vault
  okta["Okta"] -->|"OIDC login"| vault
  vault -->|"dynamic users"| pg[("PostgreSQL")]
  vault -->|"assumed-role creds"| sts["AWS STS"]
```

## What it demonstrates

| Area | Implementation |
| --- | --- |
| HA and storage | Integrated Raft storage, 3 replicas with zone anti-affinity, separate audit volume (`helm/vault-values.yaml`). |
| Auto-unseal | `seal "awskms"`; the KMS key and an IRSA role scoped to that key are in `terraform/aws-unseal`. No unseal keys handled by people at restart. |
| TLS everywhere | Listener and Raft peers use a cert-manager certificate. |
| Vault as code | `terraform/vault-config`: mounts, auth methods, roles, and policies loaded from `policies/*.hcl`. |
| Auth methods | Kubernetes (pods, ESO), JWT (GitLab CI `id_tokens`, bound to one project, protected `main`), OIDC (Okta groups → `platform-admin`). |
| Secrets engines | KV v2 (versioned static secrets); database (dynamic PostgreSQL users, 1 h TTL, auto-revoked); AWS (15-minute assumed-role credentials for CI). |
| Least privilege | Default-deny policies per consumer: `app-readonly`, `ci-deploy`, `platform-admin`. |
| Kubernetes consumption | Vault Agent injector templates DB credentials to a file; External Secrets Operator syncs KV values into a normal Secret with hourly refresh. |
| Audit | File audit device (HMAC-hashed values) on its own volume, ready to ship to Splunk or CloudWatch. |

## Deploy order

```bash
# 1. KMS key + IRSA role (needs the EKS OIDC provider from eks-platform-terragrunt)
cd terraform/aws-unseal && terraform apply

# 2. Vault (cert-manager issues the vault-tls secret first)
helm repo add hashicorp https://helm.releases.hashicorp.com
helm upgrade --install vault hashicorp/vault -n vault --create-namespace -f helm/vault-values.yaml
kubectl exec -n vault vault-0 -- vault operator init   # once; store recovery keys offline

# 3. Configure Vault
export VAULT_ADDR=https://vault.example.com VAULT_TOKEN=<initial root token>
cd terraform/vault-config && terraform apply
vault token revoke -self                                # root token only for bootstrap

# 4. Consumers
helm upgrade --install external-secrets external-secrets/external-secrets -n external-secrets --create-namespace
kubectl apply -f k8s/external-secrets/ -f k8s/demo-app/
```

## Design notes

- **Dynamic over static.** Database and AWS credentials are generated per consumer and expire; a leak has a short blast radius, and revoking a lease revokes the credential.
- **Agent vs ESO.** The Agent suits short-lived credentials an app reads from a file; ESO suits config that apps expect as environment variables or Secrets. ESO also works with AWS Secrets Manager if Vault isn't available.
- **State hygiene.** Terraform state for `vault-config` contains the database admin password; keep it in an encrypted, access-restricted backend.
- **GovCloud.** Use `us-gov-west-1` in the seal stanza and partition-aware ARNs; run Vault in FIPS mode (Vault Enterprise FIPS builds) where required.

## Credits

Based on the [HashiCorp Vault Helm chart](https://github.com/hashicorp/vault-helm) (MPL 2.0), Vault tutorials, the [Terraform Vault provider](https://registry.terraform.io/providers/hashicorp/vault/latest), and [External Secrets Operator](https://github.com/external-secrets/external-secrets) (Apache 2.0) docs.

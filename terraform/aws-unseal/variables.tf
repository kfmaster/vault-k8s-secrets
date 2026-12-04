variable "oidc_provider_arn" {
  description = "EKS OIDC provider ARN (eks-platform-terragrunt output)."
  type        = string
}

variable "oidc_provider_url" {
  description = "OIDC issuer without https://, e.g. oidc.eks.us-east-1.amazonaws.com/id/EXAMPLE."
  type        = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

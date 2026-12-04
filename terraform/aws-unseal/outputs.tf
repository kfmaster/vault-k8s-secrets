output "vault_role_arn" {
  description = "Annotate the Vault ServiceAccount with this role."
  value       = aws_iam_role.vault.arn
}

output "kms_key_arn" {
  value = aws_kms_key.vault_unseal.arn
}

# Platform team (Okta group) administers engines and policies, but not
# the root of the secret data itself.
path "sys/mounts/*"        { capabilities = ["create", "read", "update", "delete", "list"] }
path "sys/policies/acl/*"  { capabilities = ["create", "read", "update", "delete", "list"] }
path "auth/*"              { capabilities = ["create", "read", "update", "delete", "list", "sudo"] }
path "sys/audit*"          { capabilities = ["read", "list", "sudo"] }
path "secret/metadata/*"   { capabilities = ["list", "read"] }

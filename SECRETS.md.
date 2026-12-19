# Secrets guide

Rule: **secrets never go in Git in plain text.** This project is for practice, but keep these habits from the start.

## Where each secret lives

| Secret | Where it is stored | Notes |
|--------|--------------------|-------|
| AWS access to ECR (Jenkins) | IAM role on the Jenkins server | No access keys to store |
| AWS access to ECR (cluster) | IAM role on the EKS nodes (Terraform) | Read-only |
| Database user and password | Kubernetes Secret `bank-secret` | Base64 is not encryption, see below |
| GitHub token for Argo CD | Argo CD, Settings -> Repositories | Read-only token for one repo |
| GitHub token for Jenkins (private repo) | Jenkins Credentials | Add only if the repo is private |
| SonarQube token | Jenkins Credentials, ID `sonartoken` | Shown once when created |
| EC2 key pair (.pem) | Your computer only | Never upload it to Git |

## Create a base64 value for a Kubernetes Secret

    echo -n 'your-value' | base64

Put the result under `data:` in the Secret. Anyone who can read the repo can decode it, so keep the repo private and treat this as practice only.

## Files that must never be committed

- `terraform.tfstate` and `*.tfvars`
- `*.pem` private keys
- Any file containing passwords, tokens or access keys

## If a secret is exposed

1. Revoke or rotate it immediately (GitHub token, SonarQube token, database password).
2. Remove it from the latest files.
3. Remember that it stays in Git history, so rotating it is the real fix.

## Better options for real use

- Sealed Secrets, SOPS or External Secrets Operator instead of a plain Secret in Git
- AWS Secrets Manager for database passwords
- Keep repositories private and give each token the smallest access it needs

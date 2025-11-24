# AWS Multi-Service Terraform Project

This repository provisions:
- VPC (public/private subnets, NAT, routing)
- ALB + HTTPS (ACM DNS validation) + Route53
- ECS (Fargate) with WordPress + simple Node app
- RDS MySQL (private)
- EC2 (private) behind ALB
- Secrets Manager for DB creds
- IAM roles with least-privilege for ECS tasks

## Quickstart
1) Copy `terraform.tfvars.example` to `terraform.tfvars` and fill values.
2) `terraform init`
3) `terraform apply -auto-approve`

## Notes
- Ensure your Route53 hosted zone for `domain_name` exists in the same AWS account.
- RDS uses small instance and skips final snapshot by default (for demo). Adjust for prod.

# Terraform: AWS, ap-southeast-2

    aws login --profile final
    eval "$(aws configure export-credentials --profile final --format env)"
    ./bootstrap-state.sh          # once: the state bucket
    terraform init
    terraform apply
    terraform plan                # must say "No changes"
    terraform destroy

Creates the VPC, two private k3s nodes, a public load balancer, ECR, two S3
buckets (backups expire after 14 days), empty secrets, the log group, the node
IAM role and the role that GitHub Actions assumes through OIDC.

State lives in the S3 bucket made by `bootstrap-state.sh`, with a lock file.
The account is shared with another project, so every resource has the
`dv-dias-abris-7316` prefix and its own VPC (10.110.0.0/16). The GitHub OIDC
provider already exists in the account and is only read.

`enable_agent=false` keeps a one-node cluster while the account's vCPU quota
is full. `budget_email` adds a monthly budget alert.

The Terraform AWS provider cannot read an `aws login` session, which is why the
credentials are exported into the shell first.

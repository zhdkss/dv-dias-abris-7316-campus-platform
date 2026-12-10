# Terraform: AWS Academy Learner Lab

    terraform init
    terraform apply
    terraform plan      # must say "No changes"
    terraform destroy

Creates the VPC, two private k3s nodes, a public load balancer, ECR, two S3
buckets, empty secrets and the log group. It creates no IAM roles (the lab
forbids it); the nodes use `LabInstanceProfile`.

Start the lab and copy "AWS CLI" credentials into `~/.aws/credentials` first.
They expire with the session. State is local and ignored by git.

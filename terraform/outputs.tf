output "url" {
  description = "Address of the application"
  value       = "http://${aws_lb.main.dns_name}"
}

output "vpc_cidr" {
  value = aws_vpc.main.cidr_block
}

output "subnets" {
  value = {
    public  = aws_subnet.public[*].cidr_block
    private = aws_subnet.private.cidr_block
  }
}

output "server_instance_id" {
  description = "aws ssm start-session --target <id>"
  value       = aws_instance.server.id
}

output "agent_instance_id" {
  value = try(aws_instance.agent[0].id, null)
}

output "registry" {
  value = aws_ecr_repository.app.repository_url
}

output "buckets" {
  value = local.buckets
}

output "secret_names" {
  value = [for s in aws_secretsmanager_secret.this : s.name]
}

output "github_role_arn" {
  description = "Set as the repository variable AWS_ROLE_ARN"
  value       = aws_iam_role.github.arn
}

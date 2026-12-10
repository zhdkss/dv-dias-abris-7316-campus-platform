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
  value = aws_instance.agent.id
}

output "registry" {
  value = aws_ecr_repository.app.repository_url
}

output "buckets" {
  value = { for k, b in aws_s3_bucket.this : k => b.bucket }
}

output "secret_names" {
  value = [for s in aws_secretsmanager_secret.this : s.name]
}

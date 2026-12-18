# k3s on two EC2 instances (the variant's fallback for managed Kubernetes).
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Joins the agent to the server. Lives only in the local state, never in git.
resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

locals {
  server_ip = cidrhost(aws_subnet.private.cidr_block, 10)
}

resource "aws_instance" "server" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.server_instance_type
  subnet_id              = aws_subnet.private.id
  private_ip             = local.server_ip
  vpc_security_group_ids = [aws_security_group.nodes.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name
  user_data = templatefile("${path.module}/user_data/server.sh", {
    token       = random_password.k3s_token.result
    k3s_version = var.k3s_version
    region      = var.region
  })

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # pods use the instance role, no keys
  }

  root_block_device {
    volume_size = 40
    volume_type = "gp3"
    encrypted   = true
  }

  lifecycle {
    ignore_changes = [ami]
  }

  tags = { Name = "${local.prefix}-server" }

  depends_on = [aws_route_table_association.private]
}

resource "aws_instance" "agent" {
  count = var.enable_agent ? 1 : 0

  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.agent_instance_type
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.nodes.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name
  # Spot: if AWS takes the capacity back, the node stops and starts again later.
  dynamic "instance_market_options" {
    for_each = var.agent_spot ? [1] : []
    content {
      market_type = "spot"
      spot_options {
        spot_instance_type             = "persistent"
        instance_interruption_behavior = "stop"
      }
    }
  }

  user_data = templatefile("${path.module}/user_data/agent.sh", {
    token       = random_password.k3s_token.result
    k3s_version = var.k3s_version
    server_ip   = local.server_ip
  })

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 40
    volume_type = "gp3"
    encrypted   = true
  }

  lifecycle {
    ignore_changes = [ami]
  }

  tags = { Name = "${local.prefix}-agent" }

  depends_on = [aws_instance.server]
}

# Load balancer names are limited to 32 characters.
resource "aws_lb" "main" {
  name                       = "${local.prefix}-alb"
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = aws_subnet.public[*].id
  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "nodes" {
  name     = "${local.prefix}-nodes"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id

  health_check {
    path                = "/healthz"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_target_group_attachment" "nodes" {
  for_each = merge(
    { server = aws_instance.server.id },
    var.enable_agent ? { agent = aws_instance.agent[0].id } : {}
  )

  target_group_arn = aws_lb_target_group.nodes.arn
  target_id        = each.value
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.nodes.arn
  }
}

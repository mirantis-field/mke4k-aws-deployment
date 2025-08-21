# Get default VPC for load balancer
data "aws_vpc" "default" {
  default = true
}

# Get subnets in the default VPC
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# Security group for the load balancer
resource "aws_security_group" "mke4_lb" {
  name_prefix = "${var.cluster_name}-lb-"
  description = "Security group for MKE 4k load balancer"
  vpc_id      = data.aws_vpc.default.id

  # Kubernetes API (6443)
  ingress {
    description = "Kubernetes API"
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Controller join API (9443)
  ingress {
    description = "Controller join API"
    from_port   = 9443
    to_port     = 9443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Ingress Controller (443)
  ingress {
    description = "Ingress Controller HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # HTTP traffic for potential redirects
  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.cluster_name}-lb-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Network Load Balancer for MKE 4k
resource "aws_lb" "mke4_nlb" {
  name               = "${var.cluster_name}-nlb"
  internal           = false
  load_balancer_type = "network"
  subnets            = data.aws_subnets.default.ids

  enable_deletion_protection = false

  tags = {
    Name = "${var.cluster_name}-nlb"
  }
}

# Target group for Kubernetes API (port 6443)
resource "aws_lb_target_group" "kube_api" {
  name     = "${var.cluster_name}-kube-api"
  port     = 6443
  protocol = "TCP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = null
    path                = null
    port                = "traffic-port"
    protocol            = "TCP"
    timeout             = 10
    unhealthy_threshold = 2
  }

  tags = {
    Name = "${var.cluster_name}-kube-api-tg"
  }
}

# Target group for Controller join API (port 9443)
resource "aws_lb_target_group" "controller_join" {
  name     = "${var.cluster_name}-ctrl-join"
  port     = 9443
  protocol = "TCP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = null
    path                = null
    port                = "traffic-port"
    protocol            = "TCP"
    timeout             = 10
    unhealthy_threshold = 2
  }

  tags = {
    Name = "${var.cluster_name}-controller-join-tg"
  }
}

# Target group for Ingress Controller (port 33001 -> 443)
resource "aws_lb_target_group" "ingress" {
  name     = "${var.cluster_name}-ingress"
  port     = 33001  # Target port as per MKE 4k requirements
  protocol = "TCP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = null
    path                = null
    port                = "traffic-port"
    protocol            = "TCP"
    timeout             = 10
    unhealthy_threshold = 2
  }

  tags = {
    Name = "${var.cluster_name}-ingress-tg"
  }
}

# Listener for Kubernetes API (6443)
resource "aws_lb_listener" "kube_api" {
  load_balancer_arn = aws_lb.mke4_nlb.arn
  port              = "6443"
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.kube_api.arn
  }
}

# Listener for Controller join API (9443)
resource "aws_lb_listener" "controller_join" {
  load_balancer_arn = aws_lb.mke4_nlb.arn
  port              = "9443"
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.controller_join.arn
  }
}

# Listener for Ingress Controller (443 -> 33001)
resource "aws_lb_listener" "ingress" {
  load_balancer_arn = aws_lb.mke4_nlb.arn
  port              = "443"
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ingress.arn
  }
}

# Attach controller instances to Kubernetes API target group
resource "aws_lb_target_group_attachment" "kube_api" {
  count            = length(aws_instance.cluster-controller)
  target_group_arn = aws_lb_target_group.kube_api.arn
  target_id        = aws_instance.cluster-controller[count.index].id
  port             = 6443
}

# Attach controller instances to Controller join API target group
resource "aws_lb_target_group_attachment" "controller_join" {
  count            = length(aws_instance.cluster-controller)
  target_group_arn = aws_lb_target_group.controller_join.arn
  target_id        = aws_instance.cluster-controller[count.index].id
  port             = 9443
}

# Attach controller instances to Ingress Controller target group
resource "aws_lb_target_group_attachment" "ingress" {
  count            = length(aws_instance.cluster-controller)
  target_group_arn = aws_lb_target_group.ingress.arn
  target_id        = aws_instance.cluster-controller[count.index].id
  port             = 33001
} 
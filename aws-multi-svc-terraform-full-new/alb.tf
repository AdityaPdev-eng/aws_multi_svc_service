#############################################
# ALB Security Group
#############################################
resource "aws_security_group" "alb" {
  name   = "${var.project}-alb-sg"
  vpc_id = aws_vpc.main.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP from internet"
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS from internet"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project}-alb-sg"
  }
}

#############################################
# Application Load Balancer
#############################################
resource "aws_lb" "alb" {
  name               = "${var.project}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [for s in aws_subnet.public : s.id]

  tags = {
    Name = "${var.project}-alb"
  }
}

#############################################
# ACM Wildcard Certificate (DNS Validation)
#############################################
# resource "aws_route53_zone" "root" {
#   name = var.domain_name
# }

data "aws_route53_zone" "root" {
  name         = var.domain_name
  private_zone = false
}

# resource "aws_acm_certificate" "wildcard" {
#   domain_name       = "*.${var.domain_name}"
#   validation_method = "DNS"

#   lifecycle {
#     create_before_destroy = true
#   }
# }

 #######################################
 # Certificate Validation
 #######################################
# resource "aws_route53_record" "cert_validation" {

# #   for_each = {
# #     for dvo in aws_acm_certificate.wildcard.domain_validation_options : dvo.domain_name => {
# #       name   = dvo.resource_record_name
# #       record = dvo.resource_record_value
# #       type   = dvo.resource_record_type
# #     }
# #   }
   
#   zone_id = aws_route53_zone.root.zone_id
#   # zone_id = data.aws_route53_zone.root.zone_id
#   name    = each.value.name
#   type    = each.value.type
#   ttl     = 60
#   records = [each.value.record]
# }
  

# resource "aws_acm_certificate_validation" "wildcard" {
#   certificate_arn         = aws_acm_certificate.wildcard.arn
#   validation_record_fqdns = [for r in aws_route53_record.cert_validation : r.fqdn]
# }

# Use existing validated ACM cert
data "aws_acm_certificate" "wildcard" {
  domain   = "*.${var.domain_name}"
  statuses = ["ISSUED"]
  most_recent = true
}

#############################################
# Target Groups
#############################################
resource "aws_lb_target_group" "tg_wp" {
  name        = "${var.project}-tg-wp"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip"

  health_check {
    path     = "/"
    matcher  = "200-399"
    interval = 30
  }
}

resource "aws_lb_target_group" "tg_node" {
  name        = "${var.project}-tg-node"
  port        = 3000
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip"

  health_check {
    path     = "/"
    matcher  = "200-399"
    interval = 30
  }
}

resource "aws_lb_target_group" "tg_ec2" {
  name        = "${var.project}-tg-ec2"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "instance"

  health_check {
    path     = "/nginx"
    matcher  = "200-399"
    interval = 30
  }
}

#############################################
# Listeners
#############################################
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 443
  protocol          = "HTTPS"
  certificate_arn    = data.aws_acm_certificate.wildcard.arn
  ssl_policy        = "ELBSecurityPolicy-2016-08"

  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "text/plain"
      status_code  = "404"
      message_body = "Not  found"
    }
  }
}

#############################################
# Listener Rules
#############################################
resource "aws_lb_listener_rule" "rule_wp" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg_wp.arn
  }

  condition {
    host_header {
      values = ["${var.subdomain_wp}.${var.domain_name}"]
    }
  }
  condition {
    path_pattern {
      values = ["/", "/blog*", "/wp-admin*"]
    }
  }
}

resource "aws_lb_listener_rule" "rule_node" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 20

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg_node.arn
  }

  condition {
    host_header {
      values = ["${var.subdomain_node}.${var.domain_name}"]
    }
  }
    condition {
    path_pattern {
      values = ["/", "/api*", "/app*"]
    }
  }
}

resource "aws_lb_listener_rule" "rule_ec2" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 30

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg_ec2.arn
  }

  condition {
    host_header {
      values = ["${var.subdomain_ec2}.${var.domain_name}"]
    }
  }
   condition {
    path_pattern {
      values = ["/", "/nginx*", "/docker*"]
    }
  }
}

#############################################
# Route53 Records for Subdomains
#############################################
resource "aws_route53_record" "wp" {
  zone_id = data.aws_route53_zone.root.zone_id

  name    = "${var.subdomain_wp}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = aws_lb.alb.dns_name
    zone_id                = aws_lb.alb.zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "node" {
  #zone_id = aws_route53_zone.root.zone_id
  zone_id = data.aws_route53_zone.root.zone_id
  name    = "${var.subdomain_node}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = aws_lb.alb.dns_name
    zone_id                = aws_lb.alb.zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "ec2" {
  #zone_id = aws_route53_zone.root.zone_id
  zone_id = data.aws_route53_zone.root.zone_id
  name    = "${var.subdomain_ec2}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = aws_lb.alb.dns_name
    zone_id                = aws_lb.alb.zone_id
    evaluate_target_health = true
  }
}

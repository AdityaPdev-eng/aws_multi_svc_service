output "alb_dns" { value = aws_lb.alb.dns_name }
output "rds_endpoint" { value = aws_db_instance.mysql.address }
output "wordpress_url" { value = "https://${var.subdomain_wp}.${var.domain_name}" }
output "node_url" { value = "https://${var.subdomain_node}.${var.domain_name}" }
output "ec2_url"  { value = "https://${var.subdomain_ec2}.${var.domain_name}" }

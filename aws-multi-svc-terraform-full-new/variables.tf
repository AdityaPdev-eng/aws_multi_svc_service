variable "aws_region" { 
  type = string
  default = "ap-southeast-2"
}

variable "project" { 
  type = string
  default = "pankaj-myproject1000"
}

variable "domain_name" {
  type        = string
  description = "Your root domain in Route53 (example.com)"
  default = "lankesh.shop"
}

variable "subdomain_wp"   { 
  type = string
  default = "wordpress"
}
variable "subdomain_node" { 
  type = string
  default = "node"
}
variable "subdomain_ec2"  { 
  type = string
  default = "ec2"
}

variable "db_name" { 
  type = string
  default = "wordpressdb"
}

variable "db_username" { 
  type = string
  default = "admin"
}
variable "db_password" { 
  type = string
  description = "RDS master password"
  sensitive = true
 default = "Qw9!Lp8#Tr6$Mn2?"
}

variable "vpc_cidr" { 
  type = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  type = list(string)
  default = ["10.0.1.0/24","10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  type = list(string)
  default = ["10.0.3.0/24","10.0.4.0/24"]
}

variable "ecs_cpu"    { 
  type = number
  default = 512
}

variable "ecs_memory" { 
  type = number
  default = 1024
}

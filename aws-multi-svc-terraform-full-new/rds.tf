resource "aws_db_subnet_group" "rds_subnets" {
  name = "${var.project}-rds-subnet-group"
  subnet_ids = [for s in aws_subnet.private : s.id]
  tags = { Name = "${var.project}-rds-subnet-group" }
}

resource "aws_security_group" "rds" {
  name = "${var.project}-rds-sg"
  vpc_id = aws_vpc.main.id
  description = "RDS SG - allow MySQL from ECS only"
   # Allow MySQL inbound only from ECS SG
  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs.id] # <-- replace with ECS SG
  }
  egress { 
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project}-rds-sg" }
}

resource "aws_db_instance" "mysql" {
  identifier              = "${var.project}-mysql"
  engine                  = "mysql"
  engine_version          = "8.0"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  storage_type            = "gp3"
  storage_encrypted       = true

  # NOTE -The IAM user/role running Terraform needs this secret permission at apply time.
  #  Secret Manager से direct username/password decode
  # username = jsondecode(aws_secretsmanager_secret_version.db_version.secret_string)["username"]
  # password = jsondecode(aws_secretsmanager_secret_version.db_version.secret_string)["password"]

  # #  Secrets Manager से username और password
  # username                = local.db_secret.username
  # password                = local.db_secret.password
  username = var.db_username
  password = var.db_password

  db_name                 = var.db_name
  db_subnet_group_name    = aws_db_subnet_group.rds_subnets.name
  vpc_security_group_ids  = [aws_security_group.rds.id]
  multi_az                = false
  publicly_accessible     = false
  skip_final_snapshot     = true
  backup_retention_period = 3
  tags = { Name = "${var.project}-rds" }
}

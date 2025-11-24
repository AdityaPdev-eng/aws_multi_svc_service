resource "aws_secretsmanager_secret" "db1" {
  name = "${var.project}-rds-credentials123"
  description = "RDS credentials for wordpress"
  tags = { project = var.project }
}

resource "aws_secretsmanager_secret_version" "db_version" {
  secret_id     = aws_secretsmanager_secret.db1.id
  secret_string = jsonencode(
    { 
      username = var.db_username, 
      password = var.db_password 
    })
}

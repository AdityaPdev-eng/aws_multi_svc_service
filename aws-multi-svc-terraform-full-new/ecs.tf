resource "aws_ecs_cluster" "cluster" {
  name = "${var.project}-cluster"
}

resource "aws_cloudwatch_log_group" "wp" {
  name = "/ecs/${var.project}-wp"
  retention_in_days = 3
}
resource "aws_cloudwatch_log_group" "node" {
  name = "/ecs/${var.project}-node"
  retention_in_days = 3
}

resource "aws_security_group" "ecs" {
  name = "${var.project}-ecs-sg"
  vpc_id = aws_vpc.main.id
  description = "ECS tasks SG - allow from ALB"
  ingress {
    from_port = 0
    to_port = 65535
    protocol = "tcp"
    security_groups = [aws_security_group.alb.id]
    description = "Allow traffic from ALB"
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project}-ecs-sg" }
}

# # Link ECS SG into RDS (allow only from ecs)
# resource "aws_security_group_rule" "rds_from_ecs" {
#   type = "ingress"
#   security_group_id = aws_security_group.rds.id
#   from_port = 3306
#   to_port = 3306
#   protocol = "tcp"
#   source_security_group_id = aws_security_group.ecs.id
#   description = "Allow MySQL from ECS SG"
# }

# WordPress Task Definition (Fargate)
resource "aws_ecs_task_definition" "wp" {
  family = "${var.project}-wp"
  requires_compatibilities = ["FARGATE"]
  network_mode = "awsvpc"
  cpu = tostring(var.ecs_cpu)
  memory = tostring(var.ecs_memory)
  execution_role_arn = aws_iam_role.ecs_exec.arn
  task_role_arn = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([
    {
      name = "wordpress"
      image = "wordpress:latest"
      essential = true
      portMappings = [
        { containerPort = 80,
         protocol = "tcp" 
         }
      ]
      logConfiguration = { 
        logDriver = "awslogs",
         options = { 
          awslogs-group = "${aws_cloudwatch_log_group.wp.name}", 
          awslogs-region = "${var.aws_region}", 
          awslogs-stream-prefix = "wordpress" 
        } 
      }
      environment = [
        { 
          name = "WORDPRESS_DB_HOST", 
          value = aws_db_instance.mysql.address 
        },
        { name = "WORDPRESS_DB_NAME",
         value = var.db_name
        }
      ]
      secrets = [
        { 
          name = "WORDPRESS_DB_USER", 
          valueFrom = "${aws_secretsmanager_secret.db1.arn}:username::" 
          # valueFrom = aws_secretsmanager_secret_version.db1.secret_string["username"]
        },
        { 
          name = "WORDPRESS_DB_PASSWORD", 
          valueFrom = "${aws_secretsmanager_secret.db1.arn}:password::" 
          # valueFrom = aws_secretsmanager_secret_version.db1.secret_string["password"]
        }
      ]
    }
  ])
}

resource "aws_ecs_service" "wp" {
  name = "${var.project}-wp-svc"
  cluster = aws_ecs_cluster.cluster.id
  task_definition = aws_ecs_task_definition.wp.arn
  desired_count = 1
  launch_type = "FARGATE"

  network_configuration {
    subnets = [for s in aws_subnet.private : s.id]  
    security_groups = [aws_security_group.ecs.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.tg_wp.arn
    container_name = "wordpress"
    container_port = 80
  } 

  depends_on = [aws_lb_listener_rule.rule_wp]
}

# Node Task (simple Hello World)
resource "aws_ecs_task_definition" "node" {
  family = "${var.project}-node"
  requires_compatibilities = ["FARGATE"]
  network_mode = "awsvpc"
  cpu = "256"
  memory = "512"
  execution_role_arn = aws_iam_role.ecs_exec.arn
  task_role_arn = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([
    {
      name = "nodeapp"
      image = "node:18" 
      command = [
        "node",
        "-e",
        "require('http').createServer((_,res)=>res.end('Hello from Node.js on ECS Fargate')).listen(3000)"
      ]
      portMappings = [
        {
          containerPort = 3000
          hostPort      = 3000 
          protocol      = "tcp"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = "${aws_cloudwatch_log_group.node.name}"
          awslogs-region        = "${var.aws_region}"
          awslogs-stream-prefix = "node"
          awslogs-create-group  = "true"
        }
      }
    }
  ])
}

# ECS  Node Service (with ALB target group)

resource "aws_ecs_service" "node" {
  name = "${var.project}-node-svc"
  cluster = aws_ecs_cluster.cluster.id
  task_definition = aws_ecs_task_definition.node.arn
  desired_count = 1
  launch_type = "FARGATE"

  network_configuration {
    subnets = [for s in aws_subnet.private : s.id]
    security_groups = [aws_security_group.ecs.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.tg_node.arn
    container_name = "nodeapp"
    container_port = 3000
  }

  depends_on = [aws_lb_listener_rule.rule_node]
}

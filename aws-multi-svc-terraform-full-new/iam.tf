# ECS execution role (pull images + logs)
data "aws_iam_policy_document" "ecs_exec_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals { 
      type = "Service" 
      identifiers = ["ecs-tasks.amazonaws.com"] 
      }
  }
}

resource "aws_iam_role" "ecs_exec" {
  name = "${var.project}-ecs-exec-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_exec_assume.json
}

resource "aws_iam_role_policy_attachment" "ecs_exec_attach" {
  role       = aws_iam_role.ecs_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy_attachment" "ecs_execsec_attach" {
  role       = aws_iam_role.ecs_exec.name
  policy_arn = "arn:aws:iam::aws:policy/SecretsManagerReadWrite"
}


#######################
# # Inline Policy for Secrets Manager Access
# resource "aws_iam_role_policy" "ecs_exec_secrets_inline" {
#   name = "${var.project}-ecs-exec-inline-secrets"
#   role = aws_iam_role.ecs_exec.id

#   policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [
#       {
#         Effect   = "Allow"
#         Action   = [
#           "secretsmanager:GetSecretValue"
#         ]
#         Resource = [
#           aws_secretsmanager_secret.db1.arn
#         ]
#       }
#     ]
#   })
# }

# # ECS task role (limited to reading specific secret)
# data "aws_iam_policy_document" "ecs_task_policy" {
#   statement {
#     actions = ["secretsmanager:GetSecretValue"]
#     resources = [aws_secretsmanager_secret.db1.arn]
#     effect = "Allow"
#   }
#   statement {
#     actions = ["logs:CreateLogStream","logs:PutLogEvents","logs:CreateLogGroup"]
#     resources = ["*"]
#     effect = "Allow"
#   }
#   version = "2012-10-17"
# }

# resource "aws_iam_role" "ecs_task" {
#   name = "${var.project}-ecs-task-role"
#   assume_role_policy = data.aws_iam_policy_document.ecs_exec_assume.json
# }

# resource "aws_iam_policy" "ecs_task_policy" {
#   name = "${var.project}-ecs-task-policy"
#   policy = data.aws_iam_policy_document.ecs_task_policy.json
# }

# resource "aws_iam_role_policy_attachment" "ecs_task_attach" {
#   role       = aws_iam_role.ecs_task.name
#   policy_arn = aws_iam_policy.ecs_task_policy.arn
  
# }

### secret read/write 



resource "aws_iam_role" "ecs_task" {
  name = "${var.project}-ecs-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_exec_assume.json
}
# इस role को Secrets Manager access दें
resource "aws_iam_role_policy_attachment" "ecs_task_secrets" {
  role       = aws_iam_role.ecs_task.name
  policy_arn = "arn:aws:iam::aws:policy/SecretsManagerReadWrite"
}




# # EC2 instance profile for the private EC2 (minimal)
# data "aws_iam_policy_document" "ec2_assume" {
#   statement { 
#     actions = ["sts:AssumeRole"] 
#     principals { 
#       type = "Service" 
#       identifiers = ["ec2.amazonaws.com"] 
#     }
#   }
# }
# resource "aws_iam_role" "ec2_role" {
#   name = "${var.project}-ec2-role"
#   assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
# }
# resource "aws_iam_instance_profile" "ec2_profile" {
#   name = "${var.project}-ec2-profile"
#   role = aws_iam_role.ec2_role.name
# }

###################### 
#############################################
# IAM Role Policy Document (EC2 Assume Role)
#############################################
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

#############################################
# IAM Role for EC2
#############################################
resource "aws_iam_role" "ec2_role" {
  name               = "${var.project}-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

#############################################
# IAM Policy for DynamoDB + Secrets Manager
#############################################
resource "aws_iam_policy" "ddb_secrets_access" {
  name        = "${var.project}-ddb-secrets-access"
  description = "Allow EC2 to access DynamoDB and Secrets Manager"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # # DynamoDB Access
      # {
      #   Effect   = "Allow"
      #   Action   = [
      #     "dynamodb:PutItem",
      #     "dynamodb:GetItem",
      #     "dynamodb:UpdateItem",
      #     "dynamodb:DeleteItem",
      #     "dynamodb:Scan",
      #     "dynamodb:Query"
      #   ]
      #   Resource = "arn:aws:dynamodb:${var.aws_region}:${var.account_id}:table/${var.dynamodb_table}"
      # },
      # Secrets Manager Access
      {
        Effect   = "Allow"
        Action   = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        # Resource = "arn:aws:secretsmanager:${var.aws_region}:${var.account_id}:secret:${var.secret_name}*"
        Resource = aws_secretsmanager_secret.db1.arn
      }
    ]
  })
}

#############################################
# Attach Policy to Role
#############################################
resource "aws_iam_role_policy_attachment" "ddb_secrets_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.ddb_secrets_access.arn
}

#############################################
# IAM Instance Profile (needed for EC2 attach)
#############################################
resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project}-ec2-profile"
  role = aws_iam_role.ec2_role.name
 
}

#############################################
# EC2 Instance with IAM Role (via Instance Profile)
#############################################
# resource "aws_instance" "ec2" {
#   ami           = var.ec2_ami
#   instance_type = "t2.micro"
#   subnet_id     = aws_subnet.public[0].id
#   key_name      = var.key_name

#   # Attach IAM Role via instance profile
#   iam_instance_profile = aws_iam_instance_profile.ec2_profile.name

#   tags = {
#     Name = "${var.project}-ec2"
#   }
# }

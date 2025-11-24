resource "aws_security_group" "ec2" {
  name = "${var.project}-ec2-sg"
  vpc_id = aws_vpc.main.id
  description = "Allow HTTP from ALB only"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
    ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project}-ec2-sg" }
}

############################################################
# UBUNTU AMI
############################################################

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical's official AWS account ID

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

############################################################
# Amazon Linux 2 AMI (latest HVM, EBS-backed, x86_64)
############################################################
# data "aws_ami" "amazon_linux_2" {
#   most_recent = true

#   owners = ["137112412989"] # Amazon official account ID

#   filter {
#     name   = "name"
#     values = ["amzn2-ami-hvm-*-x86_64-gp2"]
#   }

#   filter {
#     name   = "virtualization-type"
#     values = ["hvm"]
#   }
# }

# Artificial delay after NAT Gateway
resource "null_resource" "wait_for_nat" {
  depends_on = [aws_nat_gateway.nat]

  provisioner "local-exec" {
    command = "sleep 60" # wait 1 minute
  }
}


resource "aws_instance" "web" {
  ami = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
  subnet_id = values(aws_subnet.private)[0].id

  vpc_security_group_ids = [aws_security_group.ec2.id]
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name

 

   # Attach user_data script
  user_data = file("${path.module}/script.sh")
  

  tags = { Name = "${var.project}-ec2" }
    # now depends on wait_for_nat instead of nat directly
  depends_on = [null_resource.wait_for_nat]
}

resource "aws_lb_target_group_attachment" "ec2_attach" {
  target_group_arn = aws_lb_target_group.tg_ec2.arn
  target_id = aws_instance.web.id
  port = 80
}

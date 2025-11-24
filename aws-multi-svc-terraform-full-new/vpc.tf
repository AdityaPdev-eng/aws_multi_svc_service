resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = { Name = "${var.project}-vpc" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags = { Name = "${var.project}-igw" }
}

# Public subnets (2 AZs)
resource "aws_subnet" "public" {
  for_each = toset(var.public_subnet_cidrs)
  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value
  map_public_ip_on_launch = true
  availability_zone = element(data.aws_availability_zones.available.names, index(var.public_subnet_cidrs, each.value))
  tags = { Name = "${var.project}-public-${each.value}" }
}

# Private subnets (2 AZs)
resource "aws_subnet" "private" {
  for_each = toset(var.private_subnet_cidrs)
  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value
  map_public_ip_on_launch = false
  availability_zone = element(data.aws_availability_zones.available.names, index(var.private_subnet_cidrs, each.value))
  tags = { Name = "${var.project}-private-${each.value}" }
}

data "aws_availability_zones" "available" { state = "available" }

# NAT Gateways (1 per public subnet) + EIP
resource "aws_eip" "nat" {
  for_each = aws_subnet.public
   domain = "vpc"
  tags = { Name = "${var.project}-nat-eip-${each.key}" }
}

resource "aws_nat_gateway" "nat" {
  for_each = aws_subnet.public
  allocation_id = aws_eip.nat[each.key].id
  subnet_id = each.value.id
  tags = { Name = "${var.project}-nat-${each.key}" }
}

# Public route table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route { 
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "${var.project}-rt-public" }
}

resource "aws_route_table_association" "public_assoc" {
  for_each = aws_subnet.public
  subnet_id = each.value.id
  route_table_id = aws_route_table.public.id
}

# Private route tables with NAT per AZ
resource "aws_route_table" "private" {
  for_each = aws_subnet.private
  vpc_id = aws_vpc.main.id
  # choose NAT in same AZ by index matching
  route {
    cidr_block = "0.0.0.0/0"
     nat_gateway_id = one([
      for k, nat in aws_nat_gateway.nat : nat.id
      if nat.subnet_id != null && aws_subnet.public[k].availability_zone == each.value.availability_zone
    ])
  }
  tags = { Name = "${var.project}-rt-private-${each.key}" }
}

resource "aws_route_table_association" "private_assoc" {
  for_each = aws_subnet.private
  subnet_id = each.value.id
  route_table_id = aws_route_table.private[each.key].id
}

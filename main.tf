provider "aws" {
  region = "us-east-1"
}

# Data source to get the latest Amazon Linux 2 AMI
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]
  
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
  
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Data source to get available availability zones
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "demotf_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  
  tags = {
    Name = "productiontf-vpc"
  }
}

resource "aws_internet_gateway" "demotf_igw" {
  vpc_id = aws_vpc.demotf_vpc.id
  
  tags = {
    Name = "productiontf-igw"
  }
}

resource "aws_subnet" "demotf_subnet" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.demotf_vpc.id
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  
  tags = {
    Name = "productiontf-subnet"
  }
}

resource "aws_route_table" "demotf_route_table" {
  vpc_id = aws_vpc.demotf_vpc.id
  
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.demotf_igw.id
  }
  
  tags = {
    Name = "productiontf-route-table"
  }
}

resource "aws_route_table_association" "demotf_route_table_association" {
  subnet_id      = aws_subnet.demotf_subnet.id
  route_table_id = aws_route_table.demotf_route_table.id
}

resource "aws_security_group" "demotf_security_group" {
  name_prefix = "demo_sg_"
  vpc_id      = aws_vpc.demotf_vpc.id
  description = "Security group for demo instance"
  
  # SSH access
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH access"
  }
  
  # HTTP access
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP access"
  }
  
  # HTTPS access (recommended)
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS access"
  }
  
  # Allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All outbound traffic"
  }
  
  tags = {
    Name = "productiontf-security-group"
  }
}

# You can also set this as a Terraform variable in Terraform Cloud UI
variable "instance_keypair" {
  description = "AWS EC2 key pair for SSH access"
  type        = string
  default     = "derry"
  sensitive   = true
}

# Optional: Add terraform cloud backend configuration if not using CLI-driven workflow
# terraform {
#   cloud {
#     organization = "your-org-name"
#     workspaces {
#       name = "dextus"
#     }
#   }
# }

resource "aws_instance" "demo_instance" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type              = "t2.micro"
  subnet_id                  = aws_subnet.demotf_subnet.id
  key_name                   = var.instance_keypair
  vpc_security_group_ids     = [aws_security_group.demotf_security_group.id]
  associate_public_ip_address = true
  
  tags = {
    Name = "productiontf-instance"
  }
}

# Output the public IP for easy access
output "instance_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.demo_instance.public_ip
}

output "instance_public_dns" {
  description = "Public DNS name of the EC2 instance"
  value       = aws_instance.demo_instance.public_dns
}

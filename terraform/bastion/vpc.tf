resource "aws_vpc" "lab" {
  cidr_block = "10.20.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true
}

resource "aws_internet_gateway" "lab" { vpc_id = aws_vpc.lab.id }

resource "aws_subnet" "public" {
  count = 1
  vpc_id = aws_vpc.lab.id
  availability_zone = local.azs[count.index]
  cidr_block = cidrsubnet(aws_vpc.lab.cidr_block, 8, 4+count.index)
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.lab.id
  }
}

resource "aws_route_table_association" "public" {
  count = 1
  subnet_id = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

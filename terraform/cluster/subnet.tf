resource "aws_subnet" "private" {
  count = 3
  vpc_id = var.vpc_id
  availability_zone = var.azs[count.index]
  cidr_block = cidrsubnet(var.vpc_cidr, 8, 10*(count.index+1))
}

resource "aws_security_group" "bastion" {
  name_prefix = "${var.project}-bastion-"
  vpc_id = aws_vpc.lab.id
  ingress {
    protocol = "tcp"
    from_port = 22
    to_port = 22
    cidr_blocks = [var.admin_cidr]
  }
  egress {
    protocol = "-1"
    from_port = 0
    to_port = 0
    cidr_blocks = ["0.0.0.0/0"]
  }
}

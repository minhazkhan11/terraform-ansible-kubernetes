resource "aws_security_group" "nodes" {
  name_prefix = "${var.project}-nodes-"
  vpc_id = var.vpc_id
  ingress {
    protocol = "tcp"
    from_port = 22
    to_port = 22
    security_groups = [var.bastion_sg_id]
  }
  ingress {
    protocol = "-1"
    from_port = 0
    to_port = 0
    self = true
  }
  egress {
    protocol = "-1"
    from_port = 0
    to_port = 0
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "nlb" {
  name_prefix = "${var.project}-api-"
  vpc_id = var.vpc_id
  ingress {
    protocol = "tcp"
    from_port = 6443
    to_port = 6443
    security_groups = [var.bastion_sg_id, aws_security_group.nodes.id]
  }
  egress {
    protocol = "tcp"
    from_port = 6443
    to_port = 6443
    cidr_blocks = [var.vpc_cidr]
  }
}
# Dedicated target security group avoids mixing inline and standalone rules.

resource "aws_security_group" "api_target" {
  name_prefix = "${var.project}-api-target-"
  vpc_id = var.vpc_id
  ingress {
    protocol = "tcp"
    from_port = 6443
    to_port = 6443
    security_groups = [aws_security_group.nlb.id]
  }
}

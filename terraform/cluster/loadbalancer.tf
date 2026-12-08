# Stable internal endpoint; TCP passes Kubernetes TLS through unchanged.
resource "aws_lb" "api" {
  name = "${var.project}-api"
  internal = true
  load_balancer_type = "network"
  subnets = aws_subnet.private[*].id
  security_groups = [aws_security_group.nlb.id]
  enable_cross_zone_load_balancing = true
}
resource "aws_lb_target_group" "api" {
  name = "${var.project}-api"
  port = 6443
  protocol = "TCP"
  target_type = "instance"
  vpc_id = var.vpc_id
  preserve_client_ip = false
  health_check {
    protocol = "TCP"
    port = "traffic-port"
  }
}
resource "aws_lb_listener" "api" {
  load_balancer_arn = aws_lb.api.arn
  port = 6443
  protocol = "TCP"
  default_action {
    type = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }
}
resource "aws_lb_target_group_attachment" "masters" {
  for_each = {for name, node in local.nodes: name => node if node.role == "master"}
  target_group_arn = aws_lb_target_group.api.arn
  target_id = aws_instance.nodes[each.key].id
  port = 6443
}

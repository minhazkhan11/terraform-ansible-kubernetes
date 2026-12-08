output "api_endpoint" { value = "${aws_lb.api.dns_name}:6443" }

output "node_ips" { value = {for name, node in aws_instance.nodes: name => node.private_ip} }

output "key_bucket" { value = var.key_bucket }

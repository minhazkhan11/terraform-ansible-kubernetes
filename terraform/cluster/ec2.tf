resource "aws_instance" "nodes" {
  for_each = local.nodes
  ami = data.aws_ami.ubuntu.id
  instance_type = var.node_type
  subnet_id = aws_subnet.private[each.value.az].id
  associate_public_ip_address = false
  source_dest_check = false
  vpc_security_group_ids = [aws_security_group.nodes.id, aws_security_group.api_target.id]
  iam_instance_profile = var.node_profile
  # No EC2 key pair: Ansible access is bootstrapped exclusively via S3.
  user_data = templatefile("${path.module}/../../scripts/node.sh.tftpl", {bucket=var.key_bucket, region=var.region, hostname=each.key})
  # Avoid replacing healthy instances when Canonical publishes a new AMI.
  lifecycle { ignore_changes = [ami] }
  metadata_options {
    http_tokens = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted = true
  }
  tags = {Name=each.key, Role=each.value.role}
  depends_on = [aws_route_table_association.private, aws_vpc_endpoint.s3]
}

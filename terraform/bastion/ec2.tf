resource "aws_key_pair" "admin" {
  key_name_prefix = "${var.project}-"
  public_key = file(pathexpand(var.public_key_path))
}

resource "aws_instance" "bastion" {
  ami = data.aws_ami.ubuntu.id
  instance_type = var.bastion_type
  subnet_id = aws_subnet.public[0].id
  associate_public_ip_address = true
  key_name = aws_key_pair.admin.key_name
  vpc_security_group_ids = [aws_security_group.bastion.id]
  iam_instance_profile = aws_iam_instance_profile.ec2["bastion"].name
  user_data = templatefile("${path.module}/../../scripts/bastion.sh.tftpl", {bucket=aws_s3_bucket.keys.id, region=var.region, project=var.project, vpc=aws_vpc.lab.id})
  # Avoid replacing healthy instances when Canonical publishes a new AMI.
  lifecycle { ignore_changes = [ami] }
  metadata_options {
    http_tokens = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    volume_type = "gp3"
    volume_size = 20
    encrypted = true
  }
  tags = {Name="bastion", Role="bastion"}
  depends_on = [aws_route_table_association.public, aws_iam_role_policy.bastion, aws_s3_bucket_public_access_block.keys, aws_s3_bucket_server_side_encryption_configuration.keys, aws_s3_bucket_versioning.state, aws_s3_bucket_public_access_block.state, aws_s3_bucket_server_side_encryption_configuration.state, aws_iam_role_policy.node]
}

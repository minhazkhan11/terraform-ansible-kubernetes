output "bastion_ip" { value = aws_instance.bastion.public_ip }
output "bastion_id" { value = aws_instance.bastion.id }
output "state_bucket" { value = aws_s3_bucket.state.id }
output "account_id" { value = data.aws_caller_identity.current.account_id }
output "cluster_inputs" {
  value = {
    region = var.region
    project = var.project
    vpc_id = aws_vpc.lab.id
    vpc_cidr = aws_vpc.lab.cidr_block
    public_subnet_id = aws_subnet.public[0].id
    public_route_table_id = aws_route_table.public.id
    bastion_sg_id = aws_security_group.bastion.id
    key_bucket = aws_s3_bucket.keys.id
    node_profile = aws_iam_instance_profile.ec2["node"].name
    azs = local.azs
  }
}

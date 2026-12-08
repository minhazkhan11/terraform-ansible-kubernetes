data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2" {
  for_each = toset(["bastion", "node"])
  name_prefix = "${var.project}-${each.key}-"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

resource "aws_iam_role_policy" "node" {
  role = aws_iam_role.ec2["node"].id
  policy = jsonencode({Version="2012-10-17", Statement=[{Effect="Allow", Action=["s3:GetObject"], Resource="${aws_s3_bucket.keys.arn}/ssh/bastion.pub"}]})
}

resource "aws_iam_instance_profile" "ec2" {
  for_each = aws_iam_role.ec2
  name_prefix = "${var.project}-${each.key}-"
  role = each.value.name
}
data "aws_caller_identity" "current" {}
# Lab infrastructure permissions: broad EC2/ELB access, but no general IAM administration.
# Restrict further with a permission boundary/SCP for production.
resource "aws_iam_role_policy" "bastion" {
  role = aws_iam_role.ec2["bastion"].id
  policy = jsonencode({Version="2012-10-17", Statement=[
    {Effect="Allow", Action=["ec2:*","elasticloadbalancing:*"], Resource="*"},
    {Effect="Allow", Action=["iam:PassRole"], Resource=aws_iam_role.ec2["node"].arn, Condition={StringEquals={"iam:PassedToService"="ec2.amazonaws.com"}}},
    {Effect="Allow", Action=["iam:GetInstanceProfile"], Resource=aws_iam_instance_profile.ec2["node"].arn},
    {Effect="Allow", Action=["iam:CreateServiceLinkedRole"], Resource="*", Condition={StringEquals={"iam:AWSServiceName"="elasticloadbalancing.amazonaws.com"}}},
    {Effect="Allow", Action=["s3:PutObject","s3:GetObject"], Resource="${aws_s3_bucket.keys.arn}/ssh/bastion.pub"},
    {Effect="Allow", Action=["s3:ListBucket","s3:GetBucketLocation"], Resource=aws_s3_bucket.state.arn},
    {Effect="Allow", Action=["s3:GetObject","s3:PutObject"], Resource=["${aws_s3_bucket.state.arn}/cluster.tfstate","${aws_s3_bucket.state.arn}/cluster.tfstate.tflock"]},
    {Effect="Allow", Action=["s3:DeleteObject"], Resource="${aws_s3_bucket.state.arn}/cluster.tfstate.tflock"}
  ]})
}

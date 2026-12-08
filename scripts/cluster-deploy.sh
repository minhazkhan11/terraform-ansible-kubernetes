#!/usr/bin/env bash
# Runs as ansible-user on the bastion, using its EC2 IAM instance profile.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
ROOT=$PWD
export AWS_PAGER=""
source /etc/k8s-lab.env
[[ $(aws sts get-caller-identity --query Account --output text) == "$(cat .deploy/account-id)" ]]
BUCKET=$(python3 -c 'import json; print(json.load(open(".deploy/cluster.tfvars.json"))["key_bucket"])')
# Manohar-style fixed startup grace period, plus explicit verification.
echo 'Waiting 180 seconds before creating clients...'
sleep 180
aws --region "$AWS_REGION" s3 cp "s3://$BUCKET/ssh/bastion.pub" - | cmp - "$HOME/.ssh/id_rsa.pub"
C=terraform/cluster
terraform -chdir="$C" init -input=false -backend-config="$ROOT/.deploy/backend.hcl"
terraform -chdir="$C" validate
terraform -chdir="$C" plan -input=false -var-file="$ROOT/.deploy/cluster.tfvars.json" -out="$ROOT/.deploy/cluster.plan"
terraform -chdir="$C" apply -input=false "$ROOT/.deploy/cluster.plan"
ENDPOINT=$(terraform -chdir="$C" output -raw api_endpoint)
ready=0
for attempt in $(seq 1 60); do
  if bash scripts/generate-inventory.sh; then ready=1; break; fi
  sleep 10
done
[[ $ready == 1 ]]
cd ansible
ansible-playbook playbooks/site.yaml --syntax-check
ansible-playbook playbooks/site.yaml -e "api_endpoint=$ENDPOINT"

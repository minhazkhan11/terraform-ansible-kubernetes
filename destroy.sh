#!/usr/bin/env bash
# Run locally with the original AWS operator credentials. Destroy stage 2 first.
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
A=terraform/bastion
C=terraform/cluster
export AWS_PAGER=""
[[ -f "$A/terraform.tfstate" && -f .deploy/bastion.tfvars.json ]] || { echo 'Missing stage 1 state/inputs; recover state before destroying.' >&2; exit 1; }
ACCOUNT=$(terraform -chdir="$A" output -raw account_id)
[[ $(aws sts get-caller-identity --query Account --output text) == "$ACCOUNT" ]]
# Reconstruct inputs even if deployment stopped before writing .deploy files.
terraform -chdir="$A" output -json cluster_inputs > .deploy/cluster.tfvars.json
BUCKET=$(terraform -chdir="$A" output -raw state_bucket)
printf 'bucket = "%s"\nkey = "cluster.tfstate"\nregion = "ap-south-1"\nencrypt = true\nuse_lockfile = true\n' "$BUCKET" > .deploy/backend.hcl
read -r -p 'Destroy ALL lab resources and cluster data? Type destroy: ' reply
[[ $reply == destroy ]] || exit 1
terraform -chdir="$C" init -input=false -backend-config="$ROOT/.deploy/backend.hcl"
terraform -chdir="$C" destroy -input=false -auto-approve -var-file="$ROOT/.deploy/cluster.tfvars.json"
terraform -chdir="$A" destroy -input=false -auto-approve -var-file="$ROOT/.deploy/bastion.tfvars.json"
rm -f .deploy/bastion-id .deploy/bastion.plan .deploy/cluster.plan

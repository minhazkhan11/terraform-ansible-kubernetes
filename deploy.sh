#!/usr/bin/env bash
# Run locally; only stage 1 runs here. Stage 2 and Ansible run on the bastion.
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
umask 077
for bin in aws terraform python3 curl ssh ssh-keygen tar; do command -v "$bin" >/dev/null || { echo "Missing $bin" >&2; exit 1; }; done
export AWS_PAGER=""
aws sts get-caller-identity
if [[ -f .deploy/account-id ]]; then
  [[ $(aws sts get-caller-identity --query Account --output text) == "$(cat .deploy/account-id)" ]] || { echo "AWS account mismatch" >&2; exit 1; }
fi
mkdir -p .deploy
KEY=${ADMIN_KEY:-$HOME/.ssh/k8s-ha-admin}
mkdir -p "$(dirname "$KEY")"
if [[ ! -f "$KEY" ]]; then ssh-keygen -t ed25519 -N '' -f "$KEY"; fi
[[ -f "$KEY.pub" ]]
# Generate local variables once. Retain this file and the stage 1 state.
if [[ ! -f .deploy/bastion.tfvars.json ]]; then
  IP=${ADMIN_CIDR:-$(curl -fsSL https://checkip.amazonaws.com)/32}
  python3 - "$KEY.pub" "$IP" <<'PY'
import json,sys,os,pathlib
p=pathlib.Path('.deploy/bastion.tfvars.json')
p.write_text(json.dumps(dict(public_key_path=str(pathlib.Path(sys.argv[1]).resolve()), admin_cidr=sys.argv[2], region='ap-south-1', project=os.environ.get('PROJECT','k8s-ha-lab')),indent=2)+'\n')
PY
fi
A=terraform/bastion
terraform -chdir="$A" init -input=false
terraform -chdir="$A" validate
terraform -chdir="$A" plan -input=false -var-file="$ROOT/.deploy/bastion.tfvars.json" -out="$ROOT/.deploy/bastion.plan"
# Explicit approval protects against surprise AWS charges. No further manual steps.
if [[ ${AUTO_APPROVE:-0} != 1 ]]; then read -r -p 'Create/update billable AWS infrastructure? Type yes: ' reply; [[ $reply == yes ]] || exit 1; fi
terraform -chdir="$A" apply -input=false "$ROOT/.deploy/bastion.plan"
IP=$(terraform -chdir="$A" output -raw bastion_ip)
ID=$(terraform -chdir="$A" output -raw bastion_id)
BUCKET=$(terraform -chdir="$A" output -raw state_bucket)
ACCOUNT=$(terraform -chdir="$A" output -raw account_id)
terraform -chdir="$A" output -json cluster_inputs > .deploy/cluster.tfvars.json
python3 - "$BUCKET" <<'PY'
import sys,pathlib
pathlib.Path('.deploy/backend.hcl').write_text('bucket = "'+sys.argv[1]+'"\nkey = "cluster.tfstate"\nregion = "ap-south-1"\nencrypt = true\nuse_lockfile = true\n')
PY
printf '%s\n' "$ACCOUNT" > .deploy/account-id
# Protect against accidentally provisioning a new SSH identity for existing nodes.
if [[ -f .deploy/bastion-id && $(cat .deploy/bastion-id) != "$ID" ]]; then
  echo 'Bastion was replaced; existing node SSH keys may be stale. Review/rekey or destroy cluster before continuing.' >&2; exit 1
fi
printf '%s\n' "$ID" > .deploy/bastion-id
SSH=(ssh -i "$KEY" -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new "ubuntu@$IP")
ready=0
for attempt in $(seq 1 60); do
  if "${SSH[@]}" true; then ready=1; break; fi
  sleep 10
done
[[ $ready == 1 ]]
"${SSH[@]}" 'sudo timeout 1800 cloud-init status --wait && sudo test -f /var/lib/k8s-bastion-ready'
# Send only source files and non-secret inputs, never local private keys or state.
"${SSH[@]}" 'sudo install -d -m 700 -o ansible-user -g ansible-user /home/ansible-user/k8s-ha'
tar --exclude=.terraform --exclude='*.tfstate*' --exclude='*.plan' --exclude=inventory.ini -czf - terraform/cluster scripts ansible .deploy/cluster.tfvars.json .deploy/backend.hcl .deploy/account-id | "${SSH[@]}" 'sudo -u ansible-user tar -xzf - -C /home/ansible-user/k8s-ha'
"${SSH[@]}" 'sudo -iu ansible-user bash /home/ansible-user/k8s-ha/scripts/cluster-deploy.sh'
echo "Deployment verified. Bastion: $IP"

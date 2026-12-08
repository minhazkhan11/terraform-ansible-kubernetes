#!/usr/bin/env bash
# Requires Terraform and outbound access to the Terraform registry. No AWS resources are created.
set -euo pipefail
cd "$(dirname "$0")"
for script in deploy.sh destroy.sh validate.sh scripts/*.sh scripts/*.tftpl; do bash -n "$script"; done
for stage in bastion cluster; do
  terraform -chdir="terraform/$stage" init -backend=false -input=false
  terraform -chdir="terraform/$stage" validate
done
if command -v ansible-playbook >/dev/null; then
  (cd ansible && ansible-playbook -i 'localhost,' playbooks/site.yaml --syntax-check)
else
  echo 'Ansible not installed locally; deployment checks playbook syntax on the bastion.'
fi

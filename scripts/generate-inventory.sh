#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../ansible"
source /etc/k8s-lab.env
# Filter by VPC and project, not just Name, to avoid unrelated instances.
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
aws ec2 describe-instances --region "$AWS_REGION" --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Project,Values=$PROJECT" 'Name=instance-state-name,Values=running' --output json > "$tmp"
python3 - "$tmp" <<'PY2'
import json,sys,pathlib
nodes={}
for r in json.load(open(sys.argv[1]))['Reservations']:
 for i in r['Instances']:
  t={x['Key']:x['Value'] for x in i.get('Tags',[])}
  if t.get('Role') in ('master','worker'):
   name=t['Name']
   if name in nodes: raise SystemExit('Duplicate node: '+name)
   nodes[name]=i['PrivateIpAddress']
expected={f'{r}-{n}' for r in ('master','worker') for n in range(1,4)}
if set(nodes)!=expected: raise SystemExit(f'Expected six nodes, got {nodes}; retry after EC2 starts')
lines=[]
for group,role in [('masters','master'),('workers','worker')]:
 lines += [f'[{group}]']+[f'{n} ansible_host={nodes[n]}' for n in sorted(nodes) if n.startswith(role+'-')]+['']
lines += ['[k8s_cluster:children]','masters','workers']
pathlib.Path('inventories/inventory.ini').write_text('\n'.join(lines)+'\n')
PY2
ansible-inventory --graph

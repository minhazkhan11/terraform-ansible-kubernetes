# Terraform + Ansible + kubeadm: AWS HA Kubernetes lab

One local command creates a bastion, then runs Terraform and Ansible **on the bastion** to build three control-plane and three worker EC2 instances. Inspired by [Manohar's controller/client automation](https://github.com/Manohar-1305/terraform-ansible-setup); this is an independent implementation, not a verbatim copy. No EKS.

## Architecture
- Mumbai (`ap-south-1`), one VPC `10.20.0.0/16`, one public subnet `10.20.4.0/24`, three private subnets `10.20.10.0/24`, `10.20.20.0/24`, `10.20.30.0/24` in distinct available AZs.
- One public Ubuntu 24.04 bastion (`t3.small`, 20 GiB gp3), six private Ubuntu nodes (`t3.medium`, 30 GiB gp3 each). Only the bastion accepts SSH from your IPv4 /32.
- IGW, one NAT gateway, private route table, S3 gateway endpoint, internal TCP NLB on 6443, stacked etcd (three control planes).
- Two private S3 buckets: one for the **public** SSH key, one for versioned stage 2 Terraform state with S3 lockfile. Stage 1 state stays on your local machine; back it up securely.
- Bastion IAM instance profile can provision EC2 and ELB resources and pass only the node role. The node role can read only `ssh/bastion.pub`. The private SSH key stays on bastion. No static AWS credentials are copied to the bastion.
- 180-second pause on bastion before provisioning clients, followed by key verification. Client user data retries S3 download and installs `authorized_keys`. Inventory is generated through EC2 tags and VPC ID; Ansible waits for SSH.
- Kubernetes v1.35 package channel, Calico v3.33.1 manifest, containerd, systemd cgroups. Exact Kubernetes patch and Terraform version are resolved from the respective repositories at deployment time. No automatic upgrades are intended.

## 1. Prerequisites (local Linux or WSL)
Install AWS CLI v2, Terraform >=1.10, Python 3, OpenSSH, curl and tar. Configure AWS authentication (prefer SSO/short-lived credentials). Use a dedicated AWS lab account; the operator needs permission to create EC2/VPC, ELB, IAM roles/profiles, S3 and their dependencies. Confirm three available AZs and EC2 vCPU quota (at least 14 vCPUs for these seven instances), EIP, NAT and NLB quotas. Allow outbound HTTPS to Ubuntu, HashiCorp, AWS CLI, Kubernetes, GitHub and container registries.

```bash
aws sts get-caller-identity
terraform version
bash deploy.sh
```

The script creates a local admin SSH key if needed, detects your public IPv4, creates a plan for stage 1, asks for one approval, then completes stage 2 remotely. To skip approval only after reviewing the source and costs: `AUTO_APPROVE=1 bash deploy.sh`. Optional environment variables on the first run: `ADMIN_KEY`, `ADMIN_CIDR`, `PROJECT`. The script persists inputs under `.deploy/`; don't delete these or local stage 1 state. No credentials or keys should be committed. AWS resources are billable even if the script fails.

## 2. What executes where
| Location | Files | Result |
| --- | --- | --- |
| Local | `deploy.sh`, `terraform/bastion/` | VPC, public route, bastion, IAM, two S3 buckets |
| Bastion cloud-init | `scripts/bastion.sh.tftpl` | Terraform, Ansible, AWS CLI, SSH key and S3 upload |
| Bastion | `scripts/cluster-deploy.sh`, `terraform/cluster/` | 180s delay, private routing/NAT, six nodes, internal NLB |
| Each private node | `scripts/node.sh.tftpl` | AWS CLI, ansible-user, public-key retrieval |
| Bastion | `scripts/generate-inventory.sh` | masters/workers inventory |
| Bastion | `ansible/playbooks/site.yaml` | connectivity, prerequisites, kubeadm init, CNI, join, verify |

## 3. Verification and troubleshooting
```bash
IP=$(terraform -chdir=terraform/bastion output -raw bastion_ip)
ssh -i ~/.ssh/k8s-ha-admin ubuntu@$IP
sudo cloud-init status --long
sudo tail -n 100 /var/log/k8s-bootstrap.log
sudo -iu ansible-user
cd ~/k8s-ha/ansible
ansible-inventory --graph
ansible k8s_cluster -m ping
ansible master-1 -b -m command -a 'kubectl --kubeconfig=/etc/kubernetes/admin.conf get nodes -o wide'
ansible master-1 -b -m command -a 'kubectl --kubeconfig=/etc/kubernetes/admin.conf get pods -A'
```
Expected: six Ready nodes (three control-plane, three workers). If deployment stops, inspect the specific error before rerunning `bash deploy.sh` locally. A partially initialized kubeadm node may need explicit repair; the playbooks intentionally do not reset it automatically. A replaced bastion requires controlled rekeying or rebuilding clients; a replaced control-plane node requires etcd membership repair. If your public IP changes, update `.deploy/bastion.tfvars.json` before rerunning. SSH trust uses accept-new (trust on first use) for this isolated lab; verify host fingerprints independently for production.

## 4. Cleanup
```bash
bash destroy.sh
```
Uses the original operator credentials locally, destroys the remote-state cluster first, then local-state bastion resources and S3 buckets (including state versions). This permanently deletes lab infrastructure and data. If the stage 1 apply failed before outputs were saved, recover/inspect local state and destroy that stage manually only after verifying no cluster exists. Verify the AWS console after cleanup. Never delete the state bucket before stage 2 destruction.

## Design boundaries
A single NAT gateway and bastion are cost-saving single points of failure; control-plane HA does not imply production-grade HA for the whole environment. The bastion role deliberately has broad EC2/ELB permissions, so use a dedicated lab account and restrict further for production. Cluster security group allows all east-west traffic for Calico and Kubernetes; narrow per-component rules for production. No application storage/CSI, cloud-controller-manager, backup automation, ingress controller or workload monitoring is included. S3 stores only the public key in the SSH bucket. The separate state bucket contains infrastructure metadata, not private keys. The deployment is gated by successful SSH and node readiness, but live AWS testing is still required.

References: [kubeadm HA](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/high-availability/), [kubeadm installation](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/), [Terraform S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3), [Calico requirements](https://docs.tigera.io/calico/latest/getting-started/kubernetes/requirements).

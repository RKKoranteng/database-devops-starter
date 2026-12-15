#!/usr/bin/env bash
# Runs on the database VM: installs Ansible if it's missing, then applies site.yml with the
# environment's inventory. provision.ps1 copies this folder to the VM and calls it.
#
# Usage, on the VM: sudo --preserve-env=DB_OWNER_PASSWORD bash run-playbook.sh <environment> <vm_name>
set -euo pipefail

environment="${1:?usage: run-playbook.sh <environment> <vm_name>}"
vm_name="${2:?usage: run-playbook.sh <environment> <vm_name>}"
cd "$(dirname "$0")"

if [ ! -d "inventories/$environment" ]; then
  echo "No inventory for environment '$environment' (expected inventories/$environment)" >&2
  exit 1
fi

if ! command -v ansible-playbook >/dev/null; then
  echo "Installing Ansible"
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq software-properties-common >/dev/null
  add-apt-repository --yes --update ppa:ansible/ansible >/dev/null
  apt-get install -y -qq ansible >/dev/null
fi
ansible-playbook --version | head -1

ansible-playbook -i "inventories/$environment" site.yml -e "target_vm=$vm_name"

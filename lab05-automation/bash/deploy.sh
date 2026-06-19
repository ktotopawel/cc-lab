#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo "=== 1. Sprawdzenie logowania do Azure CLI ==="
if ! az account show >/dev/null 2>&1; then
  az login
fi

echo "=== 2. Sprawdzenie klucza SSH ==="
if [ ! -f "$HOME/.ssh/id_ed25519_student.pub" ]; then
  echo "Brak klucza SSH. Tworze nowa pare kluczy..."
  ssh-keygen -t ed25519 -N "" -f "$HOME/.ssh/id_ed25519_student"
fi

echo "=== 3. Terraform: init / plan / apply ==="
cd "$ROOT_DIR/lab03-terraform"
terraform init
terraform plan
terraform apply -auto-approve

echo "=== 4. Pobieranie IP maszyny wirtualnej ==="
VM_IP="$(terraform output -raw vm_public_ip)"
echo "VM_IP=$VM_IP"

echo "=== 5. Oczekiwanie na SSH ==="
while ! nc -z -v -w5 "$VM_IP" 22; do
  echo "Maszyna sie uruchamia, ponowna proba za 5 sekund..."
  sleep 5
done

echo "Port 22 otwarty! Oczekiwanie 20 sekund na wstrzyknięcie kluczy przez Azure Agent..."
sleep 20

echo "=== 6. Przygotowanie inventory Ansible ==="
cd "$ROOT_DIR/lab04-ansible"
cp inventory.ini.template inventory.ini
sed -i "s/<PUBLIC_IP>/$VM_IP/g" inventory.ini

echo "=== 7. Uruchomienie kontenera Flask przez Ansible ==="
export ANSIBLE_HOST_KEY_CHECKING=False
ansible-playbook -i inventory.ini playbook-flask-container.yml --private-key="$HOME/.ssh/id_rsa"

echo "=== 8. Uruchomienie Apache przez Ansible ==="
ansible-playbook -i inventory.ini playbook-apache-task.yml --private-key="$HOME/.ssh/id_rsa"

echo
echo "=== Gotowe ==="
echo "Flask container: http://$VM_IP:5000"
echo "Apache task:     http://$VM_IP"

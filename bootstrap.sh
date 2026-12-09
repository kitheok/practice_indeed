#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
sudo apt-get update
sudo apt-get install -y ansible-core ca-certificates curl git
ansible-playbook -i localhost, -c local --ask-become-pass ansible/install-docker.yml

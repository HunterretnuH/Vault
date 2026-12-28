#!/usr/bin/env bash
set -euo pipefail

daemon_name="NetworkManager-dispatcher.service"

if systemctl is-active --quiet "$daemon_name"; then
  echo "$daemon_name already active - skipping activation..."
else
  echo "Enabling $daemon_name daemon which triggers automounts of my NAS shares..."
  sudo systemctl enable --now "$daemon_name"
  echo "Done."
fi

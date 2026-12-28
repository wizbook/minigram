#!/bin/bash
# Deploy the relay to the minigram-push VM. Secrets come from ~/.config/undergram/relay (never the repo).
set -euo pipefail
cd "$(dirname "$0")"
G=(--zone us-west1-b --project minigram-push --account paul@wizbook.ai)
S=~/.config/undergram/relay
python3 - "$S" <<'PY'
import json, sys
f = json.load(open(sys.argv[1] + '/firebase-web.json'))
json.dump({"firebase": {k: f[k] for k in ("projectId", "appId", "apiKey", "messagingSenderId")},
           "apnsKeyFile": "apns.p8", "apnsKeyId": "YZ5P5C58N2", "teamId": "L684KXDTQZ"}, open(sys.argv[1] + '/relay.json', 'w'))
PY
gcloud compute scp "${G[@]}" index.js package.json package-lock.json relay.service Caddyfile "$S/relay.json" "$S/AuthKey_YZ5P5C58N2.p8" relay:/tmp/
gcloud compute ssh relay "${G[@]}" --command 'set -e
  if ! command -v node >/dev/null; then curl -fsSL https://deb.nodesource.com/setup_22.x | sudo bash - >/dev/null; sudo apt-get install -y nodejs build-essential >/dev/null; fi
  if ! command -v caddy >/dev/null; then sudo apt-get install -y debian-keyring debian-archive-keyring apt-transport-https curl >/dev/null
    curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key | sudo gpg --batch --yes --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
    curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt | sudo tee /etc/apt/sources.list.d/caddy-stable.list >/dev/null
    sudo apt-get update >/dev/null && sudo apt-get install -y caddy >/dev/null; fi
  id relay >/dev/null 2>&1 || sudo useradd --system --home /var/lib/relay relay
  sudo mkdir -p /opt/relay /var/lib/relay
  sudo cp /tmp/index.js /tmp/package.json /tmp/package-lock.json /opt/relay/
  sudo install -m 600 /tmp/relay.json /var/lib/relay/relay.json
  sudo install -m 600 /tmp/AuthKey_YZ5P5C58N2.p8 /var/lib/relay/apns.p8
  sudo chown -R relay:relay /var/lib/relay
  cd /opt/relay && sudo npm ci --omit=dev --silent
  sudo cp /tmp/relay.service /etc/systemd/system/relay.service && sudo cp /tmp/Caddyfile /etc/caddy/Caddyfile
  rm -f /tmp/relay.json /tmp/AuthKey_YZ5P5C58N2.p8
  sudo systemctl daemon-reload && sudo systemctl enable --now relay && sudo systemctl restart relay && sudo systemctl reload caddy || sudo systemctl restart caddy
  sleep 3; sudo systemctl is-active relay; curl -s 127.0.0.1:8080/health'

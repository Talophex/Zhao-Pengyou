#!/usr/bin/env bash
# Publish the static site to an Ubuntu VM on Google Compute Engine.
# Requires the gcloud CLI and permission to create VMs in GCP_PROJECT.
set -euo pipefail

if [[ -z "${GCP_PROJECT:-}" ]]; then
  echo "Set GCP_PROJECT to your Google Cloud project id." >&2
  exit 1
fi

ZONE="${GCE_ZONE:-us-west1-b}"
INSTANCE="${GCE_INSTANCE:-zhao-pengyou}"
MACHINE="${GCE_MACHINE:-e2-micro}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

gcloud services enable compute.googleapis.com --project="$GCP_PROJECT"

if ! gcloud compute firewall-rules describe default-allow-http --project="$GCP_PROJECT" >/dev/null 2>&1 \
  && ! gcloud compute firewall-rules describe zhao-pengyou-allow-http --project="$GCP_PROJECT" >/dev/null 2>&1; then
  gcloud compute firewall-rules create zhao-pengyou-allow-http \
    --project="$GCP_PROJECT" \
    --network=default \
    --direction=INGRESS \
    --action=ALLOW \
    --rules=tcp:80 \
    --target-tags=http-server \
    --source-ranges=0.0.0.0/0
fi

if ! gcloud compute instances describe "$INSTANCE" --zone="$ZONE" --project="$GCP_PROJECT" >/dev/null 2>&1; then
  echo "Creating ${INSTANCE} (${MACHINE}) in ${ZONE}. This VM is billed to ${GCP_PROJECT}."
  gcloud compute instances create "$INSTANCE" \
    --project="$GCP_PROJECT" \
    --zone="$ZONE" \
    --machine-type="$MACHINE" \
    --image-family=ubuntu-2404-lts \
    --image-project=ubuntu-os-cloud \
    --tags=http-server \
    --boot-disk-size=10GB
fi

ready=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if gcloud compute ssh "$INSTANCE" --zone="$ZONE" --project="$GCP_PROJECT" --quiet --command="true"; then
    ready=1
    break
  fi
  sleep 10
done
if [[ "$ready" -ne 1 ]]; then
  echo "Could not SSH to ${INSTANCE}." >&2
  exit 1
fi

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
mkdir -p "$staging/site/Main" "$staging/site/Mobile"
cp "$ROOT/index.html" "$ROOT/statistics.html" "$ROOT/styles.css" "$staging/site/"
cp "$ROOT/Main/"* "$staging/site/Main/"
cp "$ROOT/Mobile/"* "$staging/site/Mobile/"
tar -C "$staging/site" -czf "$staging/site.tgz" .

gcloud compute scp --zone="$ZONE" --project="$GCP_PROJECT" \
  "$staging/site.tgz" "${INSTANCE}:/tmp/zhao-pengyou-site.tgz"

gcloud compute ssh "$INSTANCE" --zone="$ZONE" --project="$GCP_PROJECT" --quiet --command="$(cat <<'EOF'
set -euo pipefail
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y nginx
sudo mkdir -p /var/www/html
sudo tar -xzf /tmp/zhao-pengyou-site.tgz -C /var/www/html
sudo chown -R www-data:www-data /var/www/html
sudo nginx -t
sudo systemctl enable nginx
sudo systemctl restart nginx
EOF
)"

ip="$(gcloud compute instances describe "$INSTANCE" \
  --zone="$ZONE" --project="$GCP_PROJECT" \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)')"
echo "Site is at http://${ip}/"

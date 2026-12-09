#!/usr/bin/env bash
# Copy the static site onto an existing Google Compute Engine instance.
# The instance must already exist. This script does not create one.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WEB_ROOT="${WEB_ROOT:-/var/www/html}"

package_site() {
  local staging="$1"
  mkdir -p "$staging/site/Main" "$staging/site/Mobile"
  cp "$ROOT/index.html" "$ROOT/statistics.html" "$ROOT/styles.css" "$staging/site/"
  cp "$ROOT/Main/"* "$staging/site/Main/"
  cp "$ROOT/Mobile/"* "$staging/site/Mobile/"
  tar -C "$staging/site" -czf "$staging/zhao-pengyou-site.tgz" .
}

if [[ "${PUBLISH_DRY_RUN:-}" == 1 ]]; then
  staging="$(mktemp -d)"
  trap 'rm -rf "$staging"' EXIT
  package_site "$staging"
  tar -tzf "$staging/zhao-pengyou-site.tgz"
  exit 0
fi

if [[ -z "${GCP_PROJECT:-}" ]]; then
  echo "Set GCP_PROJECT to your Google Cloud project id." >&2
  exit 1
fi

if ! command -v gcloud >/dev/null 2>&1; then
  echo "Install the gcloud CLI and run gcloud auth login." >&2
  exit 1
fi

list="$(gcloud compute instances list \
  --project="$GCP_PROJECT" \
  --format="value(name,zone.basename(),status)")"

matches=()
while IFS=$'\t' read -r name zone status; do
  [[ -z "$name" ]] && continue
  if [[ -n "${GCE_INSTANCE:-}" && "$name" != "$GCE_INSTANCE" ]]; then
    continue
  fi
  if [[ -n "${GCE_ZONE:-}" && "$zone" != "$GCE_ZONE" ]]; then
    continue
  fi
  matches+=("${name}"$'\t'"${zone}"$'\t'"${status}")
done <<< "$list"

if [[ ${#matches[@]} -eq 0 ]]; then
  echo "No Compute Engine instance in project ${GCP_PROJECT} matched." >&2
  if [[ -n "$list" ]]; then
    echo "Instances:" >&2
    printf '%s\n' "$list" >&2
  fi
  exit 1
fi

if [[ ${#matches[@]} -gt 1 ]]; then
  echo "Set GCE_INSTANCE to the instance that should serve the site:" >&2
  printf '%s\n' "${matches[@]}" >&2
  exit 1
fi

IFS=$'\t' read -r INSTANCE ZONE STATUS <<< "${matches[0]}"
if [[ "$STATUS" != "RUNNING" ]]; then
  echo "Instance ${INSTANCE} in ${ZONE} is ${STATUS}. Start it, then run this script again." >&2
  exit 1
fi

echo "Publishing to ${INSTANCE} in ${ZONE}."

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
package_site "$staging"

ready=0
for _ in 1 2 3; do
  if gcloud compute ssh "$INSTANCE" --zone="$ZONE" --project="$GCP_PROJECT" --quiet --command="true"; then
    ready=1
    break
  fi
  sleep 5
done
if [[ "$ready" -ne 1 ]]; then
  echo "Could not SSH to ${INSTANCE}." >&2
  exit 1
fi

gcloud compute scp --zone="$ZONE" --project="$GCP_PROJECT" \
  "$staging/zhao-pengyou-site.tgz" \
  "$ROOT/deploy/install-on-instance.sh" \
  "${INSTANCE}:/tmp/"

gcloud compute ssh "$INSTANCE" --zone="$ZONE" --project="$GCP_PROJECT" --quiet \
  --command="WEB_ROOT=$(printf '%q' "$WEB_ROOT") bash /tmp/install-on-instance.sh"

ip="$(gcloud compute instances describe "$INSTANCE" \
  --zone="$ZONE" --project="$GCP_PROJECT" \
  --format='value(networkInterfaces[0].accessConfigs[0].natIP)')"
if [[ -n "$ip" ]]; then
  echo "Site is at http://${ip}/"
else
  echo "Updated ${INSTANCE}. It has no external IP."
fi

#!/usr/bin/env bash
# Run on the instance, from publish-gce.sh. WEB_ROOT overrides the document root.
set -euo pipefail

web_root="${WEB_ROOT:-/var/www/html}"
archive=/tmp/zhao-pengyou-site.tgz

if [[ ! -f "$archive" ]]; then
  echo "Missing ${archive}." >&2
  exit 1
fi

if systemctl is-active --quiet nginx; then
  server=nginx
elif systemctl is-active --quiet apache2; then
  server=apache2
elif systemctl is-active --quiet httpd; then
  server=httpd
elif command -v nginx >/dev/null 2>&1; then
  server=nginx
elif command -v apache2 >/dev/null 2>&1; then
  server=apache2
elif command -v httpd >/dev/null 2>&1; then
  server=httpd
else
  if ! command -v apt-get >/dev/null 2>&1; then
    echo "No nginx or Apache is installed, and apt-get is not available." >&2
    exit 1
  fi
  sudo apt-get update
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y nginx
  server=nginx
fi

sudo mkdir -p "$web_root"
sudo tar -xzf "$archive" -C "$web_root"
if id www-data >/dev/null 2>&1; then
  sudo chown -R www-data:www-data "$web_root"
elif id apache >/dev/null 2>&1; then
  sudo chown -R apache:apache "$web_root"
fi
sudo find "$web_root" -type d -exec chmod 755 {} +
sudo find "$web_root" -type f -exec chmod 644 {} +

if [[ "$server" == nginx ]]; then
  sudo nginx -t
fi
sudo systemctl enable "$server"
sudo systemctl reload "$server" || sudo systemctl restart "$server"
echo "Served ${web_root} with ${server}."

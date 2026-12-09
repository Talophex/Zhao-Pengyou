Rules and statistics for the Chinese card game Finding Friends (Zhao Pengyou).

https://www.zhao-pengyou.com/

The site is one responsive set of pages (`index.html`, `statistics.html`, and `styles.css`). `Main/` and `Mobile/` redirect to those pages.

## Publish to Compute Engine

`deploy/publish-gce.sh` copies the site onto a Compute Engine instance that is already running, then reloads nginx or Apache. It needs the [gcloud CLI](https://cloud.google.com/sdk/docs/install) and SSH access to that instance.

```bash
gcloud auth login
gcloud config set project YOUR_PROJECT_ID
GCP_PROJECT=YOUR_PROJECT_ID ./deploy/publish-gce.sh
```

When the project has one instance, that instance is used. When it has several, set `GCE_INSTANCE` to the instance name. Set `GCE_ZONE` when the same name exists in more than one zone. Pages are copied to `/var/www/html`; set `WEB_ROOT` to use another directory.

The script prints `http://EXTERNAL_IP/`. The instance needs TCP port 80 open to serve that address. Run the script again to update the pages. Point the domain's A record at the printed IP when `www.zhao-pengyou.com` should serve this copy.

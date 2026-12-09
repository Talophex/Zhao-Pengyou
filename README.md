Rules and statistics for the Chinese card game Finding Friends (Zhao Pengyou).

https://www.zhao-pengyou.com/

The site is one responsive set of pages (`index.html`, `statistics.html`, and `styles.css`). `Main/` and `Mobile/` redirect to those pages.

## Publish to Compute Engine

`deploy/publish-gce.sh` creates an e2-micro Ubuntu 24.04 VM, opens port 80, installs nginx, and copies these pages onto it. It needs the [gcloud CLI](https://cloud.google.com/sdk/docs/install) and a project where you can create virtual machines.

```bash
gcloud auth login
gcloud config set project YOUR_PROJECT_ID
GCP_PROJECT=YOUR_PROJECT_ID ./deploy/publish-gce.sh
```

The script prints `http://EXTERNAL_IP/`. Run it again to update the pages on the same VM. `GCE_ZONE` defaults to `us-west1-b` and `GCE_INSTANCE` defaults to `zhao-pengyou`.

The VM is billed to that project. An e2-micro in `us-west1`, `us-central1`, or `us-east1` can fall under the Compute Engine free tier, and the disk and network traffic can still be charged. The script does not change DNS or add HTTPS. To serve the existing domain, point its A record at the printed IP and install a certificate on the VM.

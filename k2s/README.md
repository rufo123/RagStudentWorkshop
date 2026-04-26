# K2s - Qdrant Deployment

This folder contains the PowerShell scripts to deploy **Qdrant** with **Traefik** using [K2s](https://github.com/Siemens-Healthineers/K2s) v1.7.0.

---

## Prerequisites

- K2s v1.7.0 installed and running (see [Chapter 1](../Chapter01_Setup/README.md))
- `kubectl` and `helm` available on PATH (K2s installs these)

---

## Scripts

| Script | Purpose |
|--------|---------|
| `Deploy-Qdrant.ps1` | **Main script** - runs both steps below in order |
| `Install-Qdrant.ps1` | Installs Qdrant in Kubernetes with persistent storage via Helm |
| `Setup-Traefik.ps1` | Installs Traefik and configures gRPC ingress routing to Qdrant |

---

## Quick Start (recommended)

Open a **PowerShell terminal** and run the orchestrator script that handles everything:

```powershell
cd k2s
.\Deploy-Qdrant.ps1
```

This will:
1. Create the `rag-student-workshop` namespace
2. Install Qdrant via Helm with persistent storage
3. Install Traefik with a gRPC entrypoint on port **6334**
4. Create a Kubernetes Service and IngressRouteTCP to route gRPC traffic to Qdrant
5. Print the connection info (host + port) for your `appsettings.json`

---

## Running scripts individually

If you prefer to run each step separately:

```powershell
# Step 1 - Install Qdrant
.\Install-Qdrant.ps1

# Step 2 - Setup Traefik gRPC ingress
.\Setup-Traefik.ps1
```

---

## Troubleshooting Traefik

If Traefik is misbehaving, run the setup script in troubleshooting mode:

```powershell
.\Setup-Traefik.ps1 -Troubleshoot
```

This will show pod/service status and offer to clean up and reinstall.

---

## Verify

```powershell
# Check Qdrant pod
kubectl get pods -n rag-student-workshop

# Check services
kubectl get svc -n rag-student-workshop

# Check Traefik
kubectl get pods -n traefik
kubectl get svc -n traefik
```

Qdrant should be accessible via the Traefik gRPC ingress on port **6334** (the exact IP and NodePort are printed by the script).

---

## Troubleshooting: Image Pull Failures

If the deployment fails with a proxy/network error like:

```
Failed to pull image ... proxyconnect tcp: dial tcp ...: i/o timeout
```

Pre-downloaded image archives are available. Download and import them **before** running `Deploy-Qdrant.ps1`:

### Download links

| Image | Siemens Healthineers (internal) | Public (Google Drive) |
|-------|---------------------------------|-----------------------|
| `qdrant/qdrant:v1.17.1` | [SharePoint](https://healthineers-my.sharepoint.com/:u:/g/personal/rudolf_simo_siemens-healthineers_com/IQAK9nqf-82IT7sBZHNtGzhaAfWC9g8JxoxhKI8lT0WYcds) | [Google Drive](https://drive.google.com/file/d/13ZZhLsmvF5afZMmAvea2VJcsAJm2oK_d/view?usp=sharing) |
| `traefik:v3.6.8` | [SharePoint](https://healthineers-my.sharepoint.com/:u:/g/personal/rudolf_simo_siemens-healthineers_com/IQDoCSCoHoHmTa9kwkM9oOEHARB02ZfZJ9Xy8BWWBobfWjE) | [Google Drive](https://drive.google.com/file/d/1nYv7OWSeOJ6gTcVetK8Gdkwy0Uj5n7fY/view?usp=sharing) |

### Import commands

After downloading, import both images into K2s (adjust the path to where you saved the files):

```powershell
k2s image import -t C:\path\to\qdrant-v1.17.1.tar --docker-archive
k2s image import -t C:\path\to\traefik-v3.6.8.tar --docker-archive
```

Then run `.\Deploy-Qdrant.ps1` as normal — Kubernetes will use the cached images and skip the pull.

---

## Tear down

```powershell
# Remove Traefik
helm uninstall traefik -n traefik

# Remove Qdrant
helm uninstall qdrant -n rag-student-workshop

# Remove namespaces
kubectl delete namespace rag-student-workshop
kubectl delete namespace traefik

# Chapter 1 - Environment Setup

In this chapter you will install all the tools needed for the workshop and make sure everything is running.

---

## 1.1 Install .NET 9 SDK

1. Go to https://dotnet.microsoft.com/download/dotnet/9.0
2. Download and install the SDK for your operating system.
3. Open a terminal and verify:

```bash
dotnet --version
```

You should see a version starting with `9.`.

---

## 1.2 Install Ollama

Ollama lets us run Large Language Models on our own machine - no cloud needed!

1. Go to https://ollama.com/download
2. Download and install for your OS.
3. Verify it works:

```bash
ollama --version
```

> **On Siemens Healthineers intranet?** Ollama downloads may be blocked by ZScaler until you
> accept the GenAI usage prompt. Open [https://ollama.com](https://ollama.com) in your browser,
> accept the prompt, then proceed with the installation.

---

## 1.3 Pull the models

We need two models:

| Model | What it does |
|-------|-------------|
| `mistral:7b` | Generates text answers (the "brain" of our app) |
| `bge-m3` | Converts text into numbers (vectors) so we can search |

Run these commands (**this will download several GB**, be patient):

> **On Siemens Healthineers intranet?** If `ollama pull` hangs or fails, open
> [https://ollama.com](https://ollama.com) in your browser and accept the GenAI usage prompt first.

```bash
ollama pull mistral:7b
ollama pull bge-m3
```

After pulling, verify they are available:

```bash
ollama list
```

You should see both `mistral:7b` and `bge-m3` in the list.

---

## 1.4 Install K2s (Lightweight Kubernetes)

We will use **K2s** to run a **Qdrant** vector database inside a lightweight Kubernetes cluster.

1. Go to https://github.com/Siemens-Healthineers/K2s/releases/tag/v1.7.0
2. Scroll to the bottom of the release page and download the **Source code (zip)**.
3. Extract the zip into a folder of your choice.
4. **Unblock the extracted files** — Windows may block execution of files downloaded from the internet.
   Open **PowerShell** (not cmd) and run:

   ```powershell
   Get-ChildItem -Path "C:\path\to\K2s-1.7.0" -Recurse | Unblock-File
   ```

   > If you skip this step, the installer will fail with an error like:
   > ```
   > File ... Invoke-ExecScript.ps1 cannot be loaded. The file is not digitally signed.
   > You cannot run this script on the current system.
   > ```

5. From the extracted folder, run the installer in **cmd** (not PowerShell):

   ```cmd
   k2s.exe install
   ```

   > **Hyper-V Default Switch conflict?** If the installer fails with:
   > ```
   > [PREREQ-FAILED] Hyper-V Default Switch subnet (...) collides with K2s network configuration
   > ```
   > Open a separate **PowerShell** window and run:
   > ```powershell
   > Get-HnsNetwork | Where-Object Name -EQ 'Default Switch' | Remove-HnsNetwork
   > ```
   > Then **close PowerShell**, go back to your **cmd** window and re-run `k2s.exe install`.

6. After installation, verify K2s is running:

```powershell
k2s status
```

---

## 1.5 Deploy Qdrant via K2s

Once K2s is up and running, deploy Qdrant and Traefik using the provided scripts.

> **Note:** The `k2s` folder referenced below is the one **inside this workshop repository** (e.g. `C:\Workspaces\RagStudentWorkshop\k2s`), not the K2s installation folder you extracted in step 1.4.

### Option A: Run everything at once (recommended)

Open a **PowerShell terminal** in the workshop repository root and run:

```powershell
cd k2s
.\Deploy-Qdrant.ps1
```

This single script will:
1. Install Qdrant in Kubernetes with persistent storage (via Helm)
2. Install Traefik and configure gRPC ingress routing to Qdrant on port **6334**
3. Print the connection info you will need later

### Option B: Run each step separately

```powershell
cd k2s

# Step 1 - Install Qdrant
.\Install-Qdrant.ps1

# Step 2 - Setup Traefik gRPC ingress
.\Setup-Traefik.ps1
```

> **Proxy/network issues?** If the deployment fails with an image pull timeout, see the
> [offline image fallback guide](../k2s/README.md#troubleshooting-image-pull-failures) for pre-downloaded archives.

### What the scripts do

| Script | Purpose |
|--------|---------|
| `Deploy-Qdrant.ps1` | Main orchestrator - calls both scripts below in order |
| `Install-Qdrant.ps1` | Creates namespace, installs Qdrant via Helm with persistent storage |
| `Setup-Traefik.ps1` | Installs Traefik, configures gRPC entrypoint, creates IngressRouteTCP |

> **Important:** At the end of the script, note down the **Host** and **Port** values printed in the connection info section. You will need them in later chapters to connect to Qdrant.

After deployment, verify Qdrant is running:

```powershell
# Check Qdrant pod is running
kubectl get pods -n rag-student-workshop

# Check services
kubectl get svc -n rag-student-workshop
```

---

## 1.6 Verify everything

| Check | Command / Action | Expected |
|-------|-----------------|----------|
| .NET 9 | `dotnet --version` | `9.x.x` |
| Ollama | `ollama --version` | Version number |
| Models | `ollama list` | `mistral:7b` and `bge-m3` listed |
| K2s | `k2s status` | Cluster is running |
| Qdrant | `kubectl get pods -n rag-student-workshop` | `qdrant-0` pod is `Running` |
| Traefik | `kubectl get pods -n traefik` | Traefik pod is `Running` |

If all checks pass, you are ready for **Chapter 2**!

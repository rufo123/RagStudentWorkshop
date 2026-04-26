# Install Qdrant in Kubernetes with persistent storage
# This script sets up Qdrant with local storage in the rag-student-workshop namespace

$ErrorActionPreference = "Stop"
$namespace = "rag-student-workshop"
$tempPath = $env:TEMP
$storagePath = "/var/lib/rudo/qdrant-storage"

Write-Host "=== Qdrant Installation Script ===" -ForegroundColor Cyan
Write-Host ""

# Create temporary directory for YAML files
$yamlTempDir = Join-Path $tempPath "qdrant-install"
if (-not (Test-Path $yamlTempDir)) {
    New-Item -ItemType Directory -Path $yamlTempDir | Out-Null
}

# Create StorageClass YAML
$storageClassYaml = @"
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: local-storage
provisioner: kubernetes.io/no-provisioner
volumeBindingMode: WaitForFirstConsumer
"@

$storageClassPath = Join-Path $yamlTempDir "storageclass.yaml"
Set-Content -Path $storageClassPath -Value $storageClassYaml
Write-Host "Created StorageClass YAML at: $storageClassPath" -ForegroundColor Green

# Create PersistentVolume YAML
$pvYaml = @"
apiVersion: v1
kind: PersistentVolume
metadata:
  name: qdrant-pv
  namespace: $namespace
spec:
  capacity:
    storage: 50Gi
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: local-storage
  hostPath:
    path: /var/lib/rudo/qdrant-storage
    type: DirectoryOrCreate
"@

$pvPath = Join-Path $yamlTempDir "qdrant-pv.yaml"
Set-Content -Path $pvPath -Value $pvYaml
Write-Host "Created PersistentVolume YAML at: $pvPath" -ForegroundColor Green

# Create Qdrant values override YAML
$valuesYaml = @"
persistence:
  enabled: true
  size: 50Gi
  storageClassName: local-storage
"@

$valuesPath = Join-Path $yamlTempDir "qdrant-values-override.yaml"
Set-Content -Path $valuesPath -Value $valuesYaml
Write-Host "Created Qdrant values override YAML at: $valuesPath" -ForegroundColor Green
Write-Host ""

# Function to execute kubectl command with error handling
function Invoke-KubectlCommand {
    param(
        [string]$Command,
        [string]$Description,
        [bool]$IgnoreError = $false
    )
    
    Write-Host "Executing: $Description" -ForegroundColor Yellow
    Write-Host "Command: kubectl $Command" -ForegroundColor Gray
    
    try {
        $output = Invoke-Expression "kubectl $Command 2>&1"
        Write-Host $output
        Write-Host "? Success" -ForegroundColor Green
        Write-Host ""
        return $true
    }
    catch {
        if ($IgnoreError) {
            Write-Host "? Command failed (continuing anyway): $_" -ForegroundColor Yellow
            Write-Host ""
            return $false
        }
        else {
            Write-Host "? Error: $_" -ForegroundColor Red
            Write-Host ""
            throw
        }
    }
}

# Function to retry installation
function Install-Qdrant {
    param([bool]$IsRetry = $false)
    
    try {
        if ($IsRetry) {
            Write-Host "=== Retrying Qdrant Installation ===" -ForegroundColor Cyan
            Write-Host "Cleaning up PersistentVolume..." -ForegroundColor Yellow
            Invoke-KubectlCommand "delete pv qdrant-pv" "Delete existing PersistentVolume" -IgnoreError $true
            Start-Sleep -Seconds 3
        }
        
        # Step 0: Create namespace
        Write-Host "Step 0: Creating namespace..." -ForegroundColor Cyan
        Invoke-KubectlCommand "create namespace $namespace" "Create namespace $namespace" -IgnoreError $true
        
        # Step 1: Setup Helm repository
        Write-Host "Step 1: Setting up Qdrant Helm repository..." -ForegroundColor Cyan
        Write-Host "Command: helm repo add qdrant https://qdrant.to/helm" -ForegroundColor Gray
        $helmRepoOutput = helm repo add qdrant https://qdrant.to/helm 2>&1
        Write-Host $helmRepoOutput
        
        Write-Host "Command: helm repo update" -ForegroundColor Gray
        $helmUpdateOutput = helm repo update 2>&1
        Write-Host $helmUpdateOutput
        Write-Host "? Helm repository configured" -ForegroundColor Green
        Write-Host ""
        
        # Step 2: Initial Qdrant installation (without persistent storage)
        Write-Host "Step 2: Installing Qdrant initially..." -ForegroundColor Cyan
        Write-Host "Command: helm install qdrant qdrant/qdrant -n $namespace" -ForegroundColor Gray
        $ErrorActionPreference = "Continue"
        $initialInstall = helm install qdrant qdrant/qdrant -n $namespace 2>&1
        $ErrorActionPreference = "Stop"
        Write-Host $initialInstall
        
        # Check if installation was successful by verifying the helm release
        $helmStatus = helm list -n $namespace -o json 2>&1 | ConvertFrom-Json
        if (-not $helmStatus -or $helmStatus.Count -eq 0) {
            throw "Helm installation failed - no release found"
        }
        Write-Host "? Initial Qdrant installation completed" -ForegroundColor Green
        Write-Host ""
        
        # Wait a bit for resources to be created
        Write-Host "Waiting for initial resources to be created..." -ForegroundColor Gray
        Start-Sleep -Seconds 10
        
        # Step 3: Apply StorageClass
        Write-Host "Step 3: Applying StorageClass..." -ForegroundColor Cyan
        Invoke-KubectlCommand "apply -f `"$storageClassPath`"" "Apply StorageClass"
        
        # Step 4: Apply PersistentVolume
        Write-Host "Step 4: Applying PersistentVolume..." -ForegroundColor Cyan
        Invoke-KubectlCommand "apply -f `"$pvPath`"" "Apply PersistentVolume"
        
        # Step 5: Delete PersistentVolume to prepare for reinstall
        Write-Host "Step 5: Deleting PersistentVolume to prepare for reinstall..." -ForegroundColor Cyan
        Invoke-KubectlCommand "delete pv qdrant-pv" "Delete PersistentVolume" -IgnoreError $true
        Start-Sleep -Seconds 3
        
        # Step 6: Reapply PersistentVolume
        Write-Host "Step 6: Reapplying PersistentVolume..." -ForegroundColor Cyan
        Invoke-KubectlCommand "apply -f `"$pvPath`"" "Apply PersistentVolume"
        
        # Step 7: Clean up existing Qdrant resources
        Write-Host "Step 7: Cleaning up existing Qdrant resources..." -ForegroundColor Cyan
        Invoke-KubectlCommand "scale statefulset qdrant -n $namespace --replicas=0" "Scale down Qdrant StatefulSet" -IgnoreError $true
        Start-Sleep -Seconds 5
        Invoke-KubectlCommand "delete statefulset qdrant -n $namespace" "Delete Qdrant StatefulSet" -IgnoreError $true
        Invoke-KubectlCommand "delete pvc qdrant-storage-qdrant-0 -n $namespace" "Delete Qdrant PVC" -IgnoreError $true
        Start-Sleep -Seconds 3
        
        # Step 8: Reinstall Qdrant with persistent storage
        Write-Host "Step 8: Reinstalling Qdrant with persistent storage..." -ForegroundColor Cyan
        Write-Host "Command: helm upgrade qdrant qdrant/qdrant -n $namespace -f `"$valuesPath`"" -ForegroundColor Gray
        $ErrorActionPreference = "Continue"
        $helmOutput = helm upgrade qdrant qdrant/qdrant -n $namespace -f "$valuesPath" 2>&1
        $ErrorActionPreference = "Stop"
        Write-Host $helmOutput
        
        # Verify upgrade was successful
        $helmStatus = helm list -n $namespace -o json 2>&1 | ConvertFrom-Json
        if (-not $helmStatus -or $helmStatus.Count -eq 0) {
            throw "Helm upgrade failed - no release found"
        }
        Write-Host "? Helm upgrade with persistent storage completed" -ForegroundColor Green
        Write-Host ""
        
        
        # Step 9: Verify installation
        Write-Host "Step 9: Verifying installation..." -ForegroundColor Cyan
        Start-Sleep -Seconds 5
        
        Write-Host "Checking PVCs:" -ForegroundColor Yellow
        Invoke-KubectlCommand "get pvc -n $namespace" "Get PVCs"
        
        Write-Host "Checking Pods:" -ForegroundColor Yellow
        Invoke-KubectlCommand "get pods -n $namespace" "Get Pods"
        
        Write-Host "Waiting for Qdrant pod to be ready..." -ForegroundColor Yellow
        $maxWaitTime = 120
        $elapsedTime = 0
        $checkInterval = 5
        
        while ($elapsedTime -lt $maxWaitTime) {
            $podStatus = kubectl get pod qdrant-0 -n $namespace -o jsonpath='{.status.phase}' 2>&1
            if ($podStatus -eq "Running") {
                Write-Host "? Qdrant pod is running" -ForegroundColor Green
                Write-Host ""
                break
            }
            
            Start-Sleep -Seconds $checkInterval
            $elapsedTime += $checkInterval
            Write-Host "Waiting for pod... ($elapsedTime seconds elapsed)" -ForegroundColor Gray
        }
        
        if ($elapsedTime -ge $maxWaitTime) {
            Write-Host "? Warning: Qdrant pod did not start within $maxWaitTime seconds" -ForegroundColor Yellow
            Write-Host "Checking pod details:" -ForegroundColor Yellow
            Invoke-KubectlCommand "describe pod qdrant-0 -n $namespace" "Describe Qdrant Pod"
            throw "Pod not ready in time"
        }
        
        Write-Host "=== Qdrant Installation Completed Successfully ===" -ForegroundColor Green
        Write-Host ""
        Write-Host "To access Qdrant, run:" -ForegroundColor Cyan
        Write-Host "kubectl --namespace $namespace port-forward qdrant-0 6334:6334" -ForegroundColor White
        Write-Host ""
        
        return $true
    }
    catch {
        Write-Host "=== Installation Failed ===" -ForegroundColor Red
        Write-Host "Error: $_" -ForegroundColor Red
        return $false
    }
}

# Main execution
try {
    # First attempt
    $success = Install-Qdrant
    
    if (-not $success) {
        Write-Host ""
        $retry = Read-Host "Installation failed. Do you want to retry with PV cleanup? (Y/N)"
        if ($retry -eq "Y" -or $retry -eq "y") {
            $success = Install-Qdrant -IsRetry $true
        }
    }
    
    if (-not $success) {
        Write-Host ""
        Write-Host "Installation failed. Please check the errors above and try again." -ForegroundColor Red
        Write-Host "YAML files are located at: $yamlTempDir" -ForegroundColor Yellow
        exit 1
    }
}
finally {
    Write-Host "Temporary YAML files location: $yamlTempDir" -ForegroundColor Cyan
    Write-Host "You can delete this directory after verification if needed." -ForegroundColor Gray
}

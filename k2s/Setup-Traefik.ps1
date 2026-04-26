# Setup Traefik with gRPC support for Qdrant
# Based on: https://github.com/traefik/traefik-helm-chart
#
# This script:
# - Checks and starts k2s if needed
# - Completely removes any existing Traefik installation
# - Performs a fresh Helm install (not upgrade) to ensure clean configuration
# - Verifies the service has the gRPC port (6334) and patches if needed
# - Creates Qdrant service and IngressRouteTCP for gRPC routing
#

$ErrorActionPreference = "Stop"
$namespace = "rag-student-workshop"
$traefikNamespace = "traefik"
$tempPath = $env:TEMP

Write-Host "=== Traefik gRPC Setup for Qdrant ===" -ForegroundColor Cyan
Write-Host ""

# Troubleshooting mode
$troubleshoot = $false
if ($args.Count -gt 0 -and ($args[0] -eq "-Troubleshoot" -or $args[0] -eq "-t")) {
    $troubleshoot = $true
    Write-Host "=== TROUBLESHOOTING MODE ===" -ForegroundColor Yellow
    Write-Host ""
    kubectl get namespace traefik 2>&1
    kubectl get pods -n traefik 2>&1
    kubectl get svc -n traefik 2>&1
    $podName = kubectl get pods -n traefik -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].metadata.name}' 2>&1
    if (![string]::IsNullOrWhiteSpace($podName)) {
        kubectl describe pod $podName -n traefik 2>&1
    }
    $cleanup = Read-Host "Cleanup and reinstall? (Y/N)"
    if ($cleanup -eq "Y" -or $cleanup -eq "y") {
        helm uninstall traefik -n traefik 2>&1
        Start-Sleep -Seconds 10
    }
    else {
        exit 0
    }
}

# Setup temp directory
$yamlDir = Join-Path $tempPath "traefik-grpc-setup"
if (-not (Test-Path $yamlDir)) {
    New-Item -ItemType Directory -Path $yamlDir | Out-Null
}

# Traefik values based on official chart
$valuesYaml = @"
providers:
  kubernetesCRD:
    enabled: true
  kubernetesIngress:
    enabled: true

ports:
  web:
    port: 8000
    exposedPort: 80
    nodePort: 30080
    expose:
      default: true
  websecure:
    port: 8443
    exposedPort: 443
    nodePort: 30443
    expose:
      default: true
  grpc:
    port: 6334
    exposedPort: 6334
    nodePort: 30334
    expose:
      default: true

service:
  enabled: true
  type: LoadBalancer

deployment:
  replicas: 1

logs:
  general:
    level: INFO
"@

$valuesPath = Join-Path $yamlDir "traefik-values.yaml"
Set-Content -Path $valuesPath -Value $valuesYaml
Write-Host "Created values: $valuesPath" -ForegroundColor Green
Write-Host ""

function Invoke-Cmd {
    param([string]$Cmd, [string]$Desc, [bool]$Ignore = $false)
    Write-Host "$Desc..." -ForegroundColor Yellow
    try {
        $out = Invoke-Expression "$Cmd 2>&1"
        Write-Host $out
        Write-Host "?" -ForegroundColor Green
        Write-Host ""
        return $true
    }
    catch {
        if ($Ignore) {
            Write-Host "? $_" -ForegroundColor Yellow
            Write-Host ""
            return $false
        }
        throw
    }
}

try {
# Check k2s status
Write-Host "=== Step 0: Check k2s Status ===" -ForegroundColor Cyan
try {
    $k2sStatus = k2s status 2>&1
    Write-Host $k2sStatus
    if ($k2sStatus -match "stopped" -or $k2sStatus -match "not running") {
        Write-Host "k2s is not running. Starting k2s..." -ForegroundColor Yellow
        k2s start
        Start-Sleep -Seconds 20
        Write-Host "k2s started" -ForegroundColor Green
    }
    else {
        Write-Host "k2s is running" -ForegroundColor Green
    }
}
catch {
    Write-Host "Warning: Could not check k2s status: $_" -ForegroundColor Yellow
}
Write-Host ""
    
# Add repo
Write-Host "=== Step 1: Helm Repo ===" -ForegroundColor Cyan
Invoke-Cmd "helm repo add traefik https://traefik.github.io/charts" "Adding repo" -Ignore $true
Invoke-Cmd "helm repo update" "Updating repos"
    
# Cleanup existing installation
Write-Host "=== Step 2: Cleanup Existing Traefik ===" -ForegroundColor Cyan
$exists = helm list -n $traefikNamespace 2>&1 | Select-String "traefik"
if ($exists) {
    Write-Host "Removing existing Traefik installation..." -ForegroundColor Yellow
    helm uninstall traefik -n $traefikNamespace 2>&1
    Write-Host "Waiting for cleanup..." -ForegroundColor Yellow
    Start-Sleep -Seconds 15
        
    # Force delete service if it still exists
    $svcExists = kubectl get svc traefik -n $traefikNamespace 2>&1
    if ($svcExists -notmatch "NotFound") {
        Write-Host "Force deleting service..." -ForegroundColor Yellow
        kubectl delete svc traefik -n $traefikNamespace --force --grace-period=0 2>&1
        Start-Sleep -Seconds 5
    }
    Write-Host "Cleanup complete" -ForegroundColor Green
}
else {
    Write-Host "No existing Traefik installation found" -ForegroundColor Green
}
Write-Host ""
    
# Create namespace
Write-Host "=== Step 3: Namespace ===" -ForegroundColor Cyan
Invoke-Cmd "kubectl create namespace $traefikNamespace" "Creating namespace" -Ignore $true
Invoke-Cmd "kubectl get namespace $traefikNamespace" "Verifying"
    
# Fresh install
Write-Host "=== Step 4: Install Traefik ===" -ForegroundColor Cyan
Invoke-Cmd "helm install traefik traefik/traefik -n $traefikNamespace -f `"$valuesPath`"" "Installing"
Start-Sleep -Seconds 20
    
    
    kubectl get pods -n $traefikNamespace
    kubectl get svc -n $traefikNamespace
    Write-Host ""
    
    # Wait for ready
    Write-Host "=== Step 5: Waiting for Pod ===" -ForegroundColor Cyan
    $max = 180; $elapsed = 0
    while ($elapsed -lt $max) {
        $phase = kubectl get pods -n $traefikNamespace -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].status.phase}' 2>&1
        $ready = kubectl get pods -n $traefikNamespace -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].status.containerStatuses[0].ready}' 2>&1
        if ($phase -eq "Running" -and $ready -eq "true") {
            Write-Host "? Ready!" -ForegroundColor Green
            Write-Host ""
            break
        }
        Write-Host "$phase / $ready (${elapsed}s)" -ForegroundColor Gray
        Start-Sleep -Seconds 5
        $elapsed += 5
    }
    
    if ($elapsed -ge $max) {
        Write-Host "Warning: Pod did not become ready within timeout" -ForegroundColor Yellow
        Write-Host "Checking pod status and events..." -ForegroundColor Yellow
        kubectl get pods -n $traefikNamespace
        $podName = kubectl get pods -n $traefikNamespace -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].metadata.name}' 2>&1
        if (![string]::IsNullOrWhiteSpace($podName)) {
            kubectl describe pod $podName -n $traefikNamespace
        }
        throw "Traefik pod failed to start"
    }
    
    # Verify service has gRPC port
    Write-Host "=== Step 6: Verify Service Ports ===" -ForegroundColor Cyan
    $svcPorts = kubectl get svc traefik -n $traefikNamespace -o jsonpath='{.spec.ports[*].port}' 2>&1
    Write-Host "Service ports: $svcPorts" -ForegroundColor White
    if ($svcPorts -notmatch "6334") {
        Write-Host "ERROR: gRPC port 6334 not found in service!" -ForegroundColor Red
        Write-Host "Attempting to patch service..." -ForegroundColor Yellow
        
        # Create patch file
        $patchFile = Join-Path $yamlDir "service-patch.json"
        $patchContent = @'
[
  {
    "op": "add",
    "path": "/spec/ports/-",
    "value": {
      "name": "grpc",
      "port": 6334,
      "targetPort": "grpc",
      "protocol": "TCP"
    }
  }
]
'@
        Set-Content -Path $patchFile -Value $patchContent -Encoding UTF8
        kubectl patch svc traefik -n $traefikNamespace --type=json --patch-file="$patchFile" 2>&1
        Start-Sleep -Seconds 3
        
        $svcPorts = kubectl get svc traefik -n $traefikNamespace -o jsonpath='{.spec.ports[*].port}' 2>&1
        Write-Host "Updated service ports: $svcPorts" -ForegroundColor White
        if ($svcPorts -notmatch "6334") {
            Write-Host "ERROR: Failed to add gRPC port to service" -ForegroundColor Red
            throw "Service configuration failed"
        }
    }
    Write-Host "? Service has all required ports" -ForegroundColor Green
    Write-Host ""
    
    
    # Qdrant service
    Write-Host "=== Step 7: Qdrant Service ===" -ForegroundColor Cyan
    $qdrantSvc = @"
apiVersion: v1
kind: Service
metadata:
  name: qdrant-grpc
  namespace: $namespace
spec:
  selector:
    app.kubernetes.io/name: qdrant
  ports:
    - name: grpc
      port: 6334
      targetPort: 6334
      protocol: TCP
"@
    $svcPath = Join-Path $yamlDir "qdrant-service.yaml"
    Set-Content -Path $svcPath -Value $qdrantSvc
    Invoke-Cmd "kubectl apply -f `"$svcPath`"" "Creating service"
    kubectl get svc qdrant-grpc -n $namespace
    Write-Host ""
    
    
    
    # IngressRouteTCP
    Write-Host "=== Step 8: IngressRouteTCP ===" -ForegroundColor Cyan
    
    # Create IngressRouteTCP YAML with proper escaping
    $ingressYaml = @"
apiVersion: traefik.io/v1alpha1
kind: IngressRouteTCP
metadata:
  name: qdrant-grpc
  namespace: $namespace
spec:
  entryPoints:
    - grpc
  routes:
    - match: HostSNI(``*``)
      services:
        - name: qdrant-grpc
          port: 6334
"@
    $ingressPath = Join-Path $yamlDir "qdrant-ingress.yaml"
    Set-Content -Path $ingressPath -Value $ingressYaml -Encoding UTF8
    Invoke-Cmd "kubectl apply -f `"$ingressPath`"" "Creating ingress"
    kubectl get ingressroutetcp -n $namespace
    Write-Host ""
    
    # Connection info
    Write-Host "=== Connection Info ===" -ForegroundColor Green
    
    # Get master node IP (using simpler jsonpath)
    $masterNodeIP = kubectl get nodes kubemaster -o jsonpath='{.status.addresses[0].address}' 2>&1
    
    # Get NodePort for gRPC (using simpler jsonpath - grpc is first port)
    $nodePort = kubectl get svc -n $traefikNamespace traefik -o jsonpath='{.spec.ports[0].nodePort}' 2>&1
    
    kubectl get svc -n $traefikNamespace traefik
    Write-Host ""
    Write-Host "Connect to Qdrant via Traefik:" -ForegroundColor Cyan
    if (![string]::IsNullOrWhiteSpace($masterNodeIP) -and ![string]::IsNullOrWhiteSpace($nodePort)) {
        Write-Host "  ${masterNodeIP}:${nodePort} (Master Node IP + NodePort)" -ForegroundColor White
        Write-Host ""
        Write-Host "  Update your appsettings.json with:" -ForegroundColor Yellow
        Write-Host "  `"Qdrant`": {" -ForegroundColor Gray
        Write-Host "    `"Host`": `"$masterNodeIP`"," -ForegroundColor Gray
        Write-Host "    `"Port`": $nodePort" -ForegroundColor Gray
        Write-Host "  }" -ForegroundColor Gray
    }
    else {
        Write-Host "  kubectl port-forward -n $traefikNamespace svc/traefik 6334:6334" -ForegroundColor White
        Write-Host "  Then: localhost:6334" -ForegroundColor White
    }
    Write-Host ""
}
catch {
    Write-Host "? Failed: $_" -ForegroundColor Red
    exit 1
}
finally {
    Write-Host "YAML files: $yamlDir" -ForegroundColor Gray
}

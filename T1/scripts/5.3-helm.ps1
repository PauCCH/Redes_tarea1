<#
.SYNOPSIS
  Instala, muestra o desinstala los Helm Charts de la sección 5.3.
.PARAMETER Accion
  install: instala todo. status: muestra el estado. uninstall: elimina todo.
.PARAMETER Usuario
  Usuario de Docker Hub que tiene las imágenes api y capp.
.EXAMPLE
  .\5.3-helm.ps1 -Accion install -Usuario paucch
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('install', 'status', 'uninstall')]
    [string]$Accion,

    [string]$Usuario = 'paucch'
)

$ErrorActionPreference = 'Stop'

# Los programas externos no detienen el script al fallar: hay que revisar su código de salida.
function Test-Resultado([string]$Paso) {
    if ($LASTEXITCODE -ne 0) { throw "Falló: $Paso (código $LASTEXITCODE)" }
}

$charts = Join-Path $PSScriptRoot '..\helm'

# "upgrade --install" instala el chart o lo actualiza si ya existe,
# así el script se puede ejecutar varias veces sin fallar.
function Install-Chart([string]$Nombre, [string]$Chart, [string[]]$Opciones = @()) {
    Write-Host "== Instalando $Nombre" -ForegroundColor Cyan
    helm upgrade --install $Nombre (Join-Path $charts $Chart) -n default @Opciones
    Test-Resultado "instalar $Nombre"
}

function Wait-Deployments([string]$Prefijo, [string]$Namespace) {
    foreach ($app in 'api', 'capp', 'nginx') {
        kubectl rollout status "deployment/$Prefijo-$app-deployment" -n $Namespace --timeout=300s
        Test-Resultado "esperar $Prefijo-$app"
    }
}

function Show-Estado {
    helm list -A
    kubectl get 'pods,services' -n default
    kubectl get 'pods,services' -n turing-ns1
    kubectl get 'pods,services' -n turing-ns4
}

switch ($Accion) {
    'install' {
        # Descarga el operador de Elastic en la versión fijada en Chart.lock.
        helm repo add elastic https://helm.elastic.co --force-update
        Test-Resultado 'agregar el repositorio de Elastic'
        helm dependency build (Join-Path $charts 'bootstrap')
        Test-Resultado 'descargar las dependencias'

        # 1. bootstrap: namespaces y operador. persistent necesita el operador activo.
        Install-Chart 'bootstrap' 'bootstrap'
        kubectl rollout status statefulset/elastic-operator -n default --timeout=300s
        Test-Resultado 'esperar el operador'

        # 2. persistent: Elasticsearch y Kibana. La primera vez descarga imágenes grandes.
        Install-Chart 'persistent' 'persistent'
        Write-Host '== Esperando Elasticsearch y Kibana (varios minutos)' -ForegroundColor Cyan
        foreach ($recurso in 'elasticsearch', 'kibana') {
            kubectl wait '--for=jsonpath={.status.health}=green' "$recurso/default" -n turing-ns4 --timeout=900s
            Test-Resultado "esperar $recurso"
        }

        # 3. app: el mismo chart se instala dos veces, con valores distintos.
        $imagenes = '--set', "api.image=$Usuario/api:latest", '--set', "capp.image=$Usuario/capp:latest"
        Install-Chart 'app' 'app' $imagenes
        Install-Chart 'app-nereo' 'app' (@('-f', (Join-Path $charts 'values\nereo.yaml')) + $imagenes)
        Wait-Deployments 'turing' 'default'
        Wait-Deployments 'nereo' 'turing-ns1'

        Show-Estado
        Write-Host 'Sección 5.3 instalada.' -ForegroundColor Green
    }
    'status' { Show-Estado }
    'uninstall' {
        # Orden inverso: el operador (bootstrap) va de último porque es quien
        # administra Elasticsearch y Kibana.
        foreach ($nombre in 'app-nereo', 'app', 'persistent') {
            helm uninstall $nombre -n default --ignore-not-found
            Test-Resultado "desinstalar $nombre"
        }

        Write-Host '== Esperando a que se borren Elasticsearch y Kibana' -ForegroundColor Cyan
        $limite = (Get-Date).AddMinutes(5)
        while (kubectl get pods -n turing-ns4 --ignore-not-found -o name) {
            if ((Get-Date) -gt $limite) { throw 'Los pods de turing-ns4 no terminaron de borrarse.' }
            Start-Sleep -Seconds 3
        }

        helm uninstall bootstrap -n default --ignore-not-found
        Test-Resultado 'desinstalar bootstrap'
        Write-Host 'Sección 5.3 desinstalada.' -ForegroundColor Green
    }
}

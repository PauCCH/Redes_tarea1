<#
.SYNOPSIS
  Despliega, muestra o elimina los recursos de Kubernetes de la sección 5.2.
.PARAMETER Accion
  up: crea todo y lo prueba. status: muestra el estado. down: elimina todo.
.EXAMPLE
  .\5.2-kubectl.ps1 -Accion up
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('up', 'status', 'down')]
    [string]$Accion
)

$ErrorActionPreference = 'Stop'

# Los programas externos no detienen el script al fallar: hay que revisar su código de salida.
function Test-Resultado([string]$Paso) {
    if ($LASTEXITCODE -ne 0) { throw "Falló: $Paso (código $LASTEXITCODE)" }
}

$manifiestos = Join-Path $PSScriptRoot '..\k8s'
$namespaces = 'ns1', 'ns2', 'ns3'

function Show-Estado {
    foreach ($ns in $namespaces) {
        Write-Host "== $ns" -ForegroundColor Cyan
        kubectl get 'pods,deployments,services' -n $ns
    }
}

switch ($Accion) {
    'up' {
        # Los namespaces van primero: los demás recursos se crean dentro de ellos.
        foreach ($archivo in 'namespaces', 'pod1', 'pod2', 'pod3', 'deployment', 'service') {
            kubectl apply -f (Join-Path $manifiestos "$archivo.yaml")
            Test-Resultado "aplicar $archivo.yaml"
        }

        Write-Host '== Esperando a que todo esté listo' -ForegroundColor Cyan
        foreach ($ns in $namespaces) {
            kubectl wait --for=condition=Ready pod/pod -n $ns --timeout=300s
            Test-Resultado "esperar el pod de $ns"
        }
        kubectl rollout status deployment/nginx-deployment -n ns1 --timeout=300s
        Test-Resultado 'esperar el deployment de nginx'

        Show-Estado

        # El NodePort lo asigna Kubernetes, por eso se consulta en lugar de escribirlo fijo.
        $puerto = kubectl get service nginx-service -n ns1 -o 'jsonpath={.spec.ports[0].nodePort}'
        Test-Resultado 'consultar el NodePort'
        $codigo = curl.exe -s -o NUL -w '%{http_code}' --retry 5 --retry-all-errors "http://127.0.0.1:$puerto"
        if ($codigo -ne '200') { throw "nginx respondió con el código $codigo" }
        Write-Host "nginx disponible en http://127.0.0.1:$puerto" -ForegroundColor Green
    }
    'status' { Show-Estado }
    'down' {
        # Borra todos los recursos definidos en la carpeta, incluidos los namespaces.
        kubectl delete -f $manifiestos --ignore-not-found
        Test-Resultado 'eliminar los recursos'
        Write-Host 'Recursos de la sección 5.2 eliminados.' -ForegroundColor Green
    }
}

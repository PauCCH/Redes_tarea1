<#
.SYNOPSIS
  Construye, publica y prueba las imágenes api y capp (sección 5.1).
.PARAMETER Usuario
  Usuario de Docker Hub. Para publicar hay que ejecutar antes "docker login".
.PARAMETER SinPush
  Construye y prueba las imágenes sin publicarlas en Docker Hub.
.EXAMPLE
  .\5.1-docker.ps1 -Usuario paucch
.EXAMPLE
  .\5.1-docker.ps1 -SinPush
#>
param(
    [string]$Usuario = 'paucch',
    [switch]$SinPush
)

$ErrorActionPreference = 'Stop'

# Los programas externos no detienen el script al fallar: hay que revisar su código de salida.
function Test-Resultado([string]$Paso) {
    if ($LASTEXITCODE -ne 0) { throw "Falló: $Paso (código $LASTEXITCODE)" }
}

$carpetaDocker = Join-Path $PSScriptRoot '..\docker'
$imagenes = @(
    @{ Nombre = 'api';  Carpeta = 'api' },
    @{ Nombre = 'capp'; Carpeta = 'c-app' }
)

foreach ($imagen in $imagenes) {
    $etiqueta = "$Usuario/$($imagen.Nombre):latest"

    Write-Host "== Construyendo $etiqueta" -ForegroundColor Cyan
    docker build -t $etiqueta (Join-Path $carpetaDocker $imagen.Carpeta)
    Test-Resultado "build de $etiqueta"

    if (-not $SinPush) {
        Write-Host "== Publicando $etiqueta" -ForegroundColor Cyan
        docker push $etiqueta
        Test-Resultado "push de $etiqueta"
    }
}

# Contenedor temporal en el puerto 18080, para no chocar con otro que use el 8080.
$contenedor = 'api-prueba'
Write-Host '== Probando el API' -ForegroundColor Cyan
docker run --rm -d --name $contenedor -p 18080:8080 "$Usuario/api:latest"
Test-Resultado 'ejecución del API'

try {
    $respuesta = $null
    # El servidor tarda un momento en iniciar: se intenta hasta 10 veces.
    for ($intento = 1; $intento -le 10; $intento++) {
        Start-Sleep -Seconds 1
        $respuesta = curl.exe -s 'http://localhost:18080/hola?name=Prueba'
        if ($LASTEXITCODE -eq 0) { break }
    }
    Test-Resultado 'consulta al API'
    Write-Host "Respuesta: $respuesta"
    if ($respuesta -notmatch 'Hola Prueba') { throw 'El API no devolvió el mensaje esperado.' }
}
finally {
    # Se ejecuta siempre, aunque la prueba falle.
    docker stop $contenedor | Out-Null
}

Write-Host 'Sección 5.1 completada.' -ForegroundColor Green

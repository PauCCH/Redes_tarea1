# Tarea Corta I — Docker, Kubernetes y Helm

**Instituto Tecnológico de Costa Rica**
**Escuela de Ingeniería en Computación**
**Redes (IC7602) — Verano 2026-2027**

| Estudiante | Carné |
|---|---|
| *María Paula Castillo Chinchilla* | *2024181394* |


## Descripción

Construcción, empaquetado, despliegue y administración de aplicaciones con **Docker**, **Kubernetes**, **kubectl** y **Helm**, con énfasis en cómo Kubernetes implementa las redes (Pods, Services, Endpoints, ClusterIP, NodePort, DNS interno).


Debido a que el enunciado está escrito para sistemas Unix, todos los comandos de este proyecto se adaptaron a **PowerShell**.

## Estructura del repositorio

```text
.
├── README.md
└── T1/
    ├── docker/      # 5.1 Imágenes de Docker (api en Flask y c-app en C)
    ├── k8s/         # 5.2 Manifiestos de Kubernetes (pods, deployment, service)
    ├── helm/        # 5.3 Helm Charts (bootstrap, persistent, app) y values/
    ├── scripts/     # Scripts de PowerShell que automatizan cada sección
    └── docs/        # Diagramas, recomendaciones y conclusiones
```

## Tecnologías

| Tecnología | Versión | Uso |
|---|---|---|
| Docker Desktop | Motor 29.10.2 | Construir y ejecutar las imágenes |
| Kubernetes | v1.36.1 | Clúster local de un nodo, `docker-desktop` |
| Helm | v4.3.3 | Instalar los charts |
| Python (Flask y gunicorn) | 3.14.2 | API, código dado por el enunciado |
| C (gcc) | `gcc:latest` | Aplicación que imprime la hora, código dado por el enunciado |
| PowerShell | 5.1 o 7 | Scripts de automatización |
| Elasticsearch y Kibana | 8.6.1 | Servicios del chart `persistent` |

Los scripts se escribieron en **PowerShell** porque el proyecto se desarrolló en Windows 11 y no requiere instalar nada adicional.

Imágenes publicadas en Docker Hub: [`paucch/api`](https://hub.docker.com/r/paucch/api) y [`paucch/capp`](https://hub.docker.com/r/paucch/capp).

## Prerrequisitos

**Para ejecutar el proyecto:**

- Windows con Docker Desktop y Kubernetes habilitado
- kubectl (incluido en Docker Desktop)
- Helm
- Git
- Al menos 6 GB de memoria para Docker, porque Elasticsearch reserva 2 GB. Con WSL 2 se configura en `%UserProfile%\.wslconfig`:

  ```ini
  [wsl2]
  memory=6GB
  ```

  Después se ejecuta `wsl --shutdown` y se vuelve a abrir Docker Desktop.

**Para las pruebas manuales:** Lens, Postman, telnet, curl, wget, nslookup, tracert y nmap.

**Para publicar las imágenes:** una cuenta en Docker Hub.

## Ejecución

### 1. Preparación

```powershell
git clone https://github.com/PauCCH/Redes_tarea1.git
cd Redes_tarea1\T1\scripts
kubectl get nodes
```

El nodo `docker-desktop` debe aparecer en estado `Ready`. Si PowerShell bloquea los scripts, se pueden permitir solo en la ventana actual:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

### 2. Imágenes de Docker (sección 5.1)

```powershell
.\5.1-docker.ps1 -SinPush
```

Construye las dos imágenes y prueba el API en un contenedor temporal. Para publicarlas en otra cuenta de Docker Hub:

```powershell
docker login
.\5.1-docker.ps1 -Usuario <usuario>
```

Este paso es opcional: las secciones siguientes descargan las imágenes ya publicadas.

### 3. Recursos con kubectl (sección 5.2)

```powershell
.\5.2-kubectl.ps1 -Accion up
.\5.2-kubectl.ps1 -Accion status
.\5.2-kubectl.ps1 -Accion down
```

`up` crea los namespaces, los pods, el deployment y el service, espera a que estén listos y muestra la dirección de nginx. `down` elimina todo, **incluidos los namespaces `ns1`, `ns2` y `ns3`**.

### 4. Helm Charts (sección 5.3)

```powershell
.\5.3-helm.ps1 -Accion install
```

Con imágenes propias se agrega `-Usuario <usuario>`. La primera vez tarda varios minutos, porque descarga Elasticsearch y Kibana.

Para ver los puertos asignados al API y a nginx:

```powershell
kubectl get services -n default
kubectl get services -n turing-ns1
```

En la columna `PORT(S)`, el número después de `:` es el NodePort: `http://127.0.0.1:<NODEPORT>/hola?name=Ana`.

**Kibana y Elasticsearch** se abren con `port-forward`, cada uno en su propia ventana:

```powershell
kubectl port-forward -n turing-ns4 svc/default-kb-http 5601:5601
kubectl port-forward -n turing-ns4 svc/default-es-http 9200:9200
```

- Kibana: <https://localhost:5601> (certificado autofirmado, el navegador muestra una advertencia)
- Elasticsearch: <http://localhost:9200>

El usuario es `elastic` y la contraseña se obtiene así:

```powershell
$b64 = kubectl get secret default-es-elastic-user -n turing-ns4 -o jsonpath="{.data.elastic}"
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64))
```

Para desinstalar todo:

```powershell
.\5.3-helm.ps1 -Accion uninstall
```

Helm conserva los `CustomResourceDefinition` de Elastic al desinstalar; son definiciones y no consumen recursos.

## Arquitectura

### Recursos instalados con Helm

```mermaid
flowchart TB
    subgraph nsdef["namespace: default"]
        op["elastic-operator"]
        api["turing-api"]
        capp["turing-capp"]
        nginx["turing-nginx"]
    end
    subgraph ns1["namespace: turing-ns1"]
        napi["nereo-api: 7 réplicas"]
        ncapp["nereo-capp: 1 réplica"]
        nnginx["nereo-nginx: 5 réplicas"]
    end
    subgraph ns4["namespace: turing-ns4"]
        es["Elasticsearch"]
        kb["Kibana"]
    end
    op -->|administra| es
    op -->|administra| kb
    kb -->|consulta| es
```

`turing-ns2` y `turing-ns3` también se crean, pero no contienen recursos.

### Recorrido de una petición a nginx (sección 5.2)

```mermaid
flowchart LR
    nav["Navegador"] -->|NodePort| svc["Service nginx-service, puerto 80"]
    pod3["Pod en ns3"] -->|"nombre completo"| dns["DNS interno"]
    dns -->|"devuelve la ClusterIP"| pod3
    pod3 -->|ClusterIP| svc
    svc -->|"endpoints: app=nginx"| r1["Pod nginx 1"]
    svc --> r2["Pod nginx 2"]
    svc --> r3["... Pod nginx 10"]
```

Desde otro namespace se usa `nginx-service.ns1.svc.cluster.local`; dentro de `ns1` basta con `nginx-service`.

### Orden de instalación de los charts

```mermaid
flowchart LR
    b["bootstrap: namespaces y operador"] --> p["persistent: Elasticsearch y Kibana"] --> a["app y app-nereo: api, capp y nginx"]
```

`bootstrap` va primero porque `persistent` necesita los tipos `Elasticsearch` y `Kibana` que agrega el operador, y porque crea los namespaces que usan los demás.

## Adaptaciones a PowerShell

| Enunciado (Unix) | PowerShell |
|---|---|
| `mkdir -p` | `New-Item -ItemType Directory -Force` |
| `rm -rf` | `Remove-Item -Recurse -Force` |
| `truncate -s0` | `Clear-Content` |
| `base64 -d` | `[Convert]::FromBase64String` |
| `curl`, `wget` | `curl.exe`, `wget.exe` (sin `.exe`, en PowerShell 5.1 son alias de `Invoke-WebRequest`) |
| `traceroute` | `tracert` |

Los comandos que se ejecutan dentro de los pods siguen siendo de Linux.

## Problemas encontrados

| Problema | Solución |
|---|---|
| `pod2` quedaba en `ImagePullBackOff` | La etiqueta `centos:latest` ya no existe en Docker Hub; se usa `centos:7` ([captura](T1/docs/img/5.2.errorPod2.png)) |
| `unknown field "spec.template.metadata.spec"` en el deployment | Era un error de indentación: `spec` estaba dentro de `metadata` |
| El enunciado menciona las rutas `docker/c-app` y `docker/api/c-app` | Se usa `docker/c-app`, que es la que utilizan sus comandos |
| El chart `bootstrap` necesita descargar `eck-operator` | Se agregan los pasos `helm repo add` y `helm dependency build` |
| `platform: linux/arm64` en el chart `persistent` | Se omite, porque es solo para Mac |
| El enunciado indica el usuario `admin` para Kibana | El secret contiene el usuario `elastic` |

## Evidencias

Las capturas de cada sección están en [`T1/docs/img`](T1/docs/img), con el número de la sección al inicio del nombre.

## Conclusiones

1. Una imagen de Docker incluye la aplicación y sus dependencias. Por eso el API en Python y la aplicación en C se ejecutaron sin instalar Python ni gcc en Windows.
2. En un Dockerfile, `RUN` se ejecuta al construir la imagen y `CMD` al iniciar el contenedor. `EXPOSE` solo documenta el puerto; para publicarlo se necesita `-p`.
3. Kubernetes trabaja con un estado deseado: al cambiar `replicas` de 3 a 10 y aplicar el archivo, creó los pods que faltaban.
4. Un namespace organiza y separa nombres, pero por sí solo no aísla la red: un pod de `ns3` pudo acceder a un servicio de `ns1`.
5. La IP de un pod es temporal. Un Service ofrece una dirección estable y encuentra los pods por sus etiquetas, no por su IP.
6. El tipo de Service define desde dónde se accede: `ClusterIP` solo dentro del clúster y `NodePort` también desde fuera. `port-forward` es un túnel temporal para pruebas.
7. El DNS interno permite usar nombres en vez de IPs: el nombre corto dentro del mismo namespace y `servicio.namespace.svc.cluster.local` desde otro.
8. Una etiqueta de imagen puede dejar de existir. `centos:latest` provocó el error `ImagePullBackOff`, que se resolvió con `centos:7`.
9. Helm evita repetir archivos: `app` y `app-nereo` usan el mismo chart y solo cambian sus valores.
10. El orden de instalación importa: Elasticsearch y Kibana dependen de los tipos de recurso y del operador que instala `bootstrap`.

## Recomendaciones

1. Usar versiones específicas de las imágenes en vez de `latest`, para que el resultado no cambie con el tiempo.
2. Ante un pod que no inicia, revisar primero la sección `Events` de `kubectl describe pod` y después `kubectl logs`.
3. Validar los archivos antes de aplicarlos, con `kubectl apply --dry-run=server`, `helm lint` y `helm template`.
4. Cuidar la indentación de los YAML: un nivel incorrecto cambia el significado del archivo, como ocurrió en `deployment.yaml`.
5. Conectarse a las aplicaciones por el nombre del Service y no por la IP de un pod.
6. Usar `ClusterIP` para los servicios internos y exponer con `NodePort` solo lo que se necesite desde fuera.
7. Asignar suficiente memoria a Docker antes de instalar Elasticsearch, que reserva 2 GB.
8. Usar `helm upgrade --install` en los scripts, para poder ejecutarlos varias veces sin que fallen.
9. Esperar a que cada componente esté listo antes de instalar el siguiente, con `kubectl rollout status` o `kubectl wait`.
10. No guardar contraseñas en el repositorio; obtenerlas del Secret de Kubernetes cuando se necesiten.

## Referencias

### Enunciado

- El código base de las aplicaciones (`app.py`, `app.c`), los Dockerfiles, los manifiestos de Kubernetes (excepto `namespaces.yaml`) y los templates y valores de Helm provienen del enunciado de la *Tarea Corta I* del curso Redes (IC7602).

### Uso de inteligencia artificial

- Los scripts de `T1/scripts`, los diagramas y el borrador de las conclusiones y recomendaciones se elaboraron con apoyo de Claude Code.

### Consultas al API (sección 5.1)

- curl — manual oficial: <https://curl.se/docs/manpage.html>
- GNU Wget — manual oficial: <https://www.gnu.org/software/wget/manual/wget.html>
- Postman — Learning Center, sección *Sending requests*: <https://learning.postman.com>
- Microsoft — `Invoke-WebRequest` y alias `curl`/`wget` en PowerShell: <https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/invoke-webrequest>

### Documentación de Docker, Kubernetes y Helm

- Dockerfile: <https://docs.docker.com/reference/dockerfile/>
- Pods: <https://kubernetes.io/docs/concepts/workloads/pods/>
- Deployments: <https://kubernetes.io/docs/concepts/workloads/controllers/deployment/>
- Services: <https://kubernetes.io/docs/concepts/services-networking/service/>
- DNS para Services y Pods: <https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/>
- Helm Charts: <https://helm.sh/docs/topics/charts/>
- Archivos de valores de Helm: <https://helm.sh/docs/chart_template_guide/values_files/>

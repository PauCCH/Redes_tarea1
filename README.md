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

## Prerrequisitos

- Docker Desktop con Kubernetes habilitado
- kubectl
- Helm
- Lens
- Git
- Cuenta en Docker Hub
- telnet, curl, wget, nslookup, tracert y nmap
- Postman


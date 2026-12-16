# Gestión de Recursos · GitOps del laboratorio

Este repositorio define el despliegue en `kind-laboratorio-local`. El código, las
pruebas, los Dockerfiles y la publicación de imágenes quedan en los repositorios
de desarrollo. Argo CD lee este repositorio en GitHub, no la carpeta local.

| Contenido | Ruta |
| --- | --- |
| Proyectos y aplicaciones de Argo CD | [`argocd/`](argocd/) |
| Backend, dependencias, Job de migración e integración AWX | [`backend/k8s/`](backend/k8s/) |
| Frontend y proxy hacia el backend | [`frontend/k8s/`](frontend/k8s/) |

Tokens, contraseñas, kubeconfigs y claves privadas no se guardan en Git. Los
manifiestos solo referencian los secretos y la CA que ya existen en el clúster.
No vuelvas a ejecutar el bootstrap de secretos ni de TLS para migrar el origen.

Guías: [backend con Argo CD](docs/backend-argocd.md), [backend manual en Kind](docs/backend-kind-manual.md),
[frontend en Kind](docs/frontend-kind.md) y [configuración de AWX](docs/awx-lab.md).

## Validar sin tocar el clúster

Desde este repositorio, con `kubectl` instalado:

```bash
bash scripts/validate.sh
# Opcional: comparar con el directorio que contiene los dos repos antes de quitar k8s/.
bash scripts/validate.sh /ruta/a/checkouts-anteriores
```

## Aplicaciones en Argo CD

Registra `https://github.com/YampierPonceV/gestion-recursos-gitops.git` con acceso
de solo lectura y usa la rama `main`. Ambas aplicaciones despliegan en el
namespace `inventory-lab`.

| Aplicación | Manifiesto | Ruta de despliegue |
| --- | --- | --- |
| `gestion-recursos-backend` | [`argocd/gestion-recursos-backend.yaml`](argocd/gestion-recursos-backend.yaml) | `backend/k8s/overlays/argocd-lab-awx` |
| `gestion-recursos-frontend` | [`argocd/gestion-recursos-frontend.yaml`](argocd/gestion-recursos-frontend.yaml) | `frontend/k8s/overlays/argocd-lab` |

### Si aún aparecen los nombres anteriores

Cambiar `metadata.name` en Git no renombra una aplicación existente. Para
conservar los recursos, realiza el traspaso **una aplicación a la vez**:

1. Comprueba que `inventory-frontend-lab` ya usa GitOps como origen. Retira esa
   aplicación en la interfaz de Argo CD con **Delete → Non-cascading**.
2. Desde la raíz del repo GitOps, aplica solo el manifiesto del frontend:
   ```bash
   kubectl --context kind-laboratorio-local apply -f argocd/gestion-recursos-frontend.yaml
   ```
   Sincroniza `gestion-recursos-frontend` sin `Prune` y comprueba que esté sano.
3. Retira `inventory-lab` de la misma forma, **sin cascada**, y aplica:
   ```bash
   kubectl --context kind-laboratorio-local apply -f argocd/gestion-recursos-backend.yaml
   ```
   Haz un Sync completo, sin `Prune`, de `gestion-recursos-backend`. Verifica
   el Job de migración y el acceso desde el frontend.

No uses `apply -k argocd` durante el traspaso: crearía ambas aplicaciones nuevas
a la vez. Los `AppProject`, el namespace, los Services, los Deployments, los
secretos y los datos conservan sus nombres.

## Promover una imagen

Después de que el CI del componente publique la imagen en Docker Hub, copiar el
digest `sha256:...` del resumen de GitHub Actions, no el SHA del commit.

- Backend: editar `backend/k8s/overlays/argocd-lab/kustomization.yaml`. El overlay
  `argocd-lab-awx` hereda el mismo digest para el Deployment y el Job.
- Frontend: editar `frontend/k8s/overlays/argocd-lab/kustomization.yaml`.

Llevar el cambio a `main` en **este** repositorio y sincronizar la aplicación
correspondiente en Argo CD. No reconstruir la imagen para cambiar su digest.

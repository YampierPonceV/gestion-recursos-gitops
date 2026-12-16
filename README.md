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

## Fase 1: cambiar el repositorio fuente, sin renombrar aplicaciones

1. Publicar `main` en el repositorio privado
   `https://github.com/YampierPonceV/gestion-recursos-gitops.git`. Si se usa otra
   URL, actualizar `repoURL` y `sourceRepos` en `argocd/`.
2. Registrar ese repositorio en Argo CD con acceso GitHub de solo lectura.
   Confirmar la conexión y revisar cualquier diferencia pendiente del laboratorio
   **antes** de cambiar el origen.
3. Con la rama `main` publicada y validada, aplicar ambos `AppProject` y
   `Application` desde la raíz del repositorio GitOps:

   ```bash
   kubectl --context kind-laboratorio-local apply -k argocd
   ```

   Las aplicaciones conservan sus nombres y el namespace `inventory-lab`.
   Sus rutas nuevas son `backend/k8s/overlays/argocd-lab-awx` y
   `frontend/k8s/overlays/argocd-lab`.
4. Revisar el diff en Argo CD. Si hay que sincronizar, hacer un **Sync completo**
   y **sin Prune**, primero el backend y después el frontend. El backend
   incluye el Job de migración. Comprobar que ambos estén `Synced` y `Healthy`
   y que el frontend siga consultando la API.
5. Una vez aceptado el cambio, quitar los repositorios anteriores de
   `sourceRepos`. Mantener los manifiestos de desarrollo hasta completar el
   traspaso y actualizar los enlaces de documentación.

## Fase 2: cambiar los nombres en Argo CD

Después de verificar la fase 1, reemplazar una `Application` a la vez:

| Actual | Nueva |
| --- | --- |
| `inventory-lab` | `gestion-recursos-backend` |
| `inventory-frontend-lab` | `gestion-recursos-frontend` |

El nombre de `Application` no se cambia en sitio. El retiro de la aplicación
anterior debe ser **sin cascada** para conservar sus recursos. Registrar y
sincronizar la nueva después de retirar la anterior, sin que ambas gestionen
simultáneamente los mismos recursos. Verificar el seguimiento de los recursos
en la nueva aplicación antes de repetir con la otra. No se renombran ni
eliminan el namespace, los Services, los Deployments, los secretos o los datos.

## Promover una imagen

Después de que el CI del componente publique la imagen en Docker Hub, copiar el
digest `sha256:...` del resumen de GitHub Actions, no el SHA del commit.

- Backend: editar `backend/k8s/overlays/argocd-lab/kustomization.yaml`. El overlay
  `argocd-lab-awx` hereda el mismo digest para el Deployment y el Job.
- Frontend: editar `frontend/k8s/overlays/argocd-lab/kustomization.yaml`.

Llevar el cambio a `main` en **este** repositorio y sincronizar la aplicación
correspondiente en Argo CD. No reconstruir la imagen para cambiar su digest.

# Desplegar el backend con Argo CD en Kind

Este perfil es para `kind-laboratorio-local` y datos ficticios. No expone servicios fuera del clúster ni utiliza las credenciales de Docker Hub de GitHub Actions. El `Deployment` y el Job de migración descargan la misma imagen publicada en Docker Hub, fijada por digest en [`kustomization.yaml`](../backend/k8s/overlays/argocd-lab/kustomization.yaml). El [overlay con AWX](../backend/k8s/overlays/argocd-lab-awx) hereda ese digest.

No gestiones el mismo namespace `inventory-lab` simultáneamente con el [perfil manual](backend-kind-manual.md) y Argo CD.

## Preparar el repositorio y el clúster

1. Integra los manifiestos en `main` de este repositorio GitOps. Argo CD lee Git, no los archivos locales.
2. Confirma el contexto y que Argo CD ya está instalado:

   ```bash
   CONTEXTO=kind-laboratorio-local
   kubectl --context "$CONTEXTO" -n argocd get deployments
   kubectl kustomize backend/k8s/overlays/argocd-lab-awx
   ```

3. En Argo CD, registra `https://github.com/YampierPonceV/gestion-recursos-gitops.git` en **Settings → Repositories → Connect Repo → HTTPS**. Si el repo GitHub es privado, usa una credencial limitada a ese repositorio con **Contents: Read-only**. No uses el token de Docker Hub ni agregues credenciales a Git. Si necesitas abrir la interfaz local:

   ```bash
   kubectl --context "$CONTEXTO" -n argocd port-forward svc/argocd-server 8080:443
   ```

   Abre `https://localhost:8080` y verifica que el repositorio quede en estado `Successful`.

## Primer despliegue

Desde la raíz del repo GitOps, crea los secretos del laboratorio fuera de Git. El script es solo para un laboratorio vacío: si detecta secretos o datos previos, se detiene sin reemplazar credenciales. Para el overlay con AWX, prepara también [el proxy TLS y el secreto del token](awx-lab.md).

```bash
bash backend/k8s/overlays/argocd-lab/bootstrap-secrets.sh "$CONTEXTO"
kubectl --context "$CONTEXTO" apply -f argocd/gestion-recursos-backend.yaml
```

En Argo CD, abre **gestion-recursos-backend** y haz un **Sync** completo, sin `Prune`. La aplicación no se sincroniza automáticamente. Primero se levantan PostgreSQL y Redis, luego el Job aplica Alembic y otorga permisos al rol de ejecución. Solo si el Job termina correctamente se crea o actualiza el backend. No uses sincronización selectiva: no ejecuta el Job. Si ya existe una aplicación con el nombre anterior, sigue primero el [traspaso sin cascada](../README.md#si-aún-aparecen-los-nombres-anteriores).

Espera a que Argo CD muestre `Synced` y `Healthy`. Después, en una terminal:

```bash
kubectl --context "$CONTEXTO" -n inventory-lab port-forward svc/backend 8085:8080
```

En otra terminal:

```bash
curl --fail http://127.0.0.1:8085/live
curl --fail http://127.0.0.1:8085/health
```

Si necesitas el primer usuario administrador, créalo una sola vez. Escribe la contraseña en el prompt interactivo, nunca como argumento:

```bash
kubectl --context "$CONTEXTO" -n inventory-lab exec -it deploy/backend -- \
  flask --app wsgi:app bootstrap-admin
```

Si falla el Job, revisa los logs antes de reintentar el Sync:

```bash
kubectl --context "$CONTEXTO" -n inventory-lab logs job/inventory-migrate
```

## Promover una nueva imagen

GitHub Actions publica nuevas imágenes, pero no edita este overlay. Copia el nuevo `sha256:…` del resumen de **Publicar en Docker Hub**, actualiza `images[0].digest` en el overlay, integra el cambio a `main` y sincroniza la revisión nueva desde Argo CD. Un `Sync` debe incluir la migración completa.

La publicación y el despliegue son pasos separados: no se utiliza `latest`, ni se da acceso al clúster al runner de GitHub Actions. Para staging o producción, usa un overlay y credenciales independientes, siguiendo el [procedimiento de despliegue del backend](https://github.com/YampierPonceV/gestion-recursos-backend/blob/main/docs/deployment.md).

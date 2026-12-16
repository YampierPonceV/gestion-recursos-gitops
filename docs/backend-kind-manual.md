# Laboratorio de Kubernetes local

Este perfil es solo para Kind, con datos ficticios y sin exposición pública. Sirve para probar el backend aunque el control de publicación de Docker Hub esté bloqueado. No cambia la política de Trivy ni es un destino de Argo CD.

Para desplegar la imagen publicada desde Git, usa la [variante del laboratorio para Argo CD](backend-argocd.md) en lugar de este perfil.

## Revisar los manifiestos

Desde el directorio `backend/` del repositorio GitOps, sin usar un clúster:

```bash
kubectl kustomize k8s/overlays/lab
```

El overlay usa el namespace `inventory-lab`, la imagen local `inventory-api:local-3.14` y un Service `ClusterIP` en el puerto `8080`. La API escucha en `8000`. La imagen debe estar cargada en los nodos de Kind; Kubernetes no intentará descargarla. Si cambias el tag local, usa el mismo en el overlay y en el Job.

## Preparar PostgreSQL y Redis

Selecciona el contexto de tu clúster Kind y confirma que el namespace `inventory-lab` ya existe. Si aún no cargaste la imagen del backend, usa `kind load docker-image inventory-api:local-3.14 --name <nombre-del-clúster>` (sin el prefijo `kind-` del contexto).

Los manifiestos de dependencias viven en `k8s/overlays/lab/dependencies`, separados del backend. PostgreSQL 16 usa un volumen de 1 GiB: el clúster necesita una `StorageClass` por defecto. Redis 7.4 requiere autenticación y no guarda datos entre reinicios. Ambos servicios quedan dentro del clúster; no uses datos reales en el laboratorio.

```bash
CONTEXTO=kind-laboratorio-local  # Sustituir si el clúster tiene otro nombre.
kubectl --context "$CONTEXTO" get storageclass
kubectl kustomize k8s/overlays/lab/dependencies
```

Genera contraseñas de laboratorio en la carpeta local `.secrets/`, ignorada por Git. No muestres sus valores ni los regeneres si ya inicializaste PostgreSQL: el script de roles solo se ejecuta con un volumen vacío.

```bash
(
  set -euC
  umask 077
  dir=.secrets/inventory-lab
  mkdir -p "$dir"
  if [ ! -e "$dir/postgres.env" ]; then
    admin="$(openssl rand -hex 32)"
    api="$(openssl rand -hex 32)"
    migrate="$(openssl rand -hex 32)"
    printf 'POSTGRES_PASSWORD=%s\nINVENTORY_API_PASSWORD=%s\nINVENTORY_MIGRATE_PASSWORD=%s\n' \
      "$admin" "$api" "$migrate" > "$dir/postgres.env"
  fi
  if [ ! -e "$dir/redis.env" ]; then
    redis="$(openssl rand -hex 32)"
    printf 'REDIS_PASSWORD=%s\n' "$redis" > "$dir/redis.env"
  fi
)
```

Crea los Secrets una sola vez y levanta **solo las dependencias**:

```bash
kubectl --context "$CONTEXTO" -n inventory-lab create secret generic inventory-postgres \
  --from-env-file=.secrets/inventory-lab/postgres.env
kubectl --context "$CONTEXTO" -n inventory-lab create secret generic inventory-redis \
  --from-env-file=.secrets/inventory-lab/redis.env
kubectl --context "$CONTEXTO" apply -k k8s/overlays/lab/dependencies
kubectl --context "$CONTEXTO" -n inventory-lab rollout status statefulset/inventory-postgres --timeout=180s
kubectl --context "$CONTEXTO" -n inventory-lab rollout status deployment/inventory-redis --timeout=120s
```

## Preparar el backend y la migración

Cuando PostgreSQL y Redis estén listos, crea estos Secrets en `inventory-lab`, sin subir los valores a Git:

| Secret | Claves |
| --- | --- |
| `inventory-api` | `DATABASE_URL` (usuario de ejecución sin permisos de DDL), `JWT_SECRET_KEY` (secreto aleatorio de al menos 32 bytes), `RATELIMIT_STORAGE_URI` |
| `inventory-migrate` | `DATABASE_URL` (credencial de migración para la misma base de datos) |

El PostgreSQL del laboratorio crea la base `inventory_db` y los roles `inventory_api` e `inventory_migrate`. Usa el host `inventory-postgres:5432` en las dos URLs, con la contraseña de rol correspondiente. Usa `inventory-redis:6379` y la contraseña de Redis para la URI del limitador. El rol de ejecución todavía no tiene permisos sobre tablas: deben asignarse después de migrar, antes de arrancar la API.

## Levantar el backend

Con el contexto de Kind confirmado, las dependencias disponibles y los Secrets creados:

```bash
kubectl --context "$CONTEXTO" apply -f k8s/overlays/lab/migration-job.yaml
kubectl --context "$CONTEXTO" -n inventory-lab wait --for=condition=complete job/inventory-migrate --timeout=310s
```

El Job no es parte del overlay para poder ejecutarlo **antes** del Deployment. Si falla, revisa `kubectl -n inventory-lab logs job/inventory-migrate` y no levantes la API todavía. Tras migrar, comprueba que el rol de ejecución tenga los [permisos requeridos](https://github.com/YampierPonceV/gestion-recursos-backend/blob/main/docs/deployment.md).

Si el Job termina bien:

```bash
kubectl --context "$CONTEXTO" apply -k k8s/overlays/lab
kubectl --context "$CONTEXTO" -n inventory-lab rollout status deployment/backend --timeout=120s
kubectl --context "$CONTEXTO" -n inventory-lab port-forward svc/backend 8085:8080
```

Desde otra terminal, consulta `http://127.0.0.1:8085/live` y `http://127.0.0.1:8085/health`. El primero comprueba el proceso; el segundo requiere Redis, PostgreSQL y la revisión de Alembic esperada.

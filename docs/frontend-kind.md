# Frontend en el laboratorio Kind

## Con Argo CD

Se usa [`frontend/k8s/overlays/argocd-lab`](../frontend/k8s/overlays/argocd-lab),
con la imagen fijada por digest. Requiere el Service `backend:8080` en
`inventory-lab`. NGINX reenvía `/api/v1/` a Flask sin cambiar la ruta.

Después de sincronizar `gestion-recursos-frontend`, abre un túnel local:

```bash
kubectl --context kind-laboratorio-local -n inventory-lab \
  port-forward svc/frontend 8081:8080
```

Abre `http://localhost:8081`. `GET /healthz` debe responder `ok` y
`GET /api/v1/auth/me` debe responder `401` sin sesión, lo que confirma que la
solicitud llega al backend.

## Perfil manual para probar solo la interfaz

Usa [`frontend/k8s/lab`](../frontend/k8s/lab) **solo si Argo CD no gestiona ese
Deployment**. Este perfil no conecta con Flask. Desde el repo de desarrollo del
frontend, construye y carga la imagen en el clúster Kind elegido:

```bash
CLUSTER=laboratorio-local
docker build -t gestion-recursos-frontend:kind .
kind load docker-image gestion-recursos-frontend:kind --name "$CLUSTER"
```

Desde la raíz del repo GitOps, con el namespace creado:

```bash
kubectl --context kind-laboratorio-local -n inventory-lab \
  apply -k frontend/k8s/lab
kubectl --context kind-laboratorio-local -n inventory-lab \
  rollout status deployment/frontend --timeout=120s
```

Usa el mismo `port-forward` de arriba. Verás el inicio de sesión, pero no se
podrá autenticar sin la API.

# AWX en el laboratorio Kind

El [proxy TLS de laboratorio](../backend/k8s/awx-tls-lab) expone
`https://awx-tls.awx.svc.cluster.local` como `ClusterIP`. Solo reenvía ping,
lanzamiento de la plantilla `17` y consultas a jobs. Flask valida el certificado;
el tramo entre el proxy y AWX es HTTP interno, sin Ingress público.

## Primera instalación del proxy

Desde la raíz del repo GitOps, confirma el contexto. No vuelvas a ejecutar el
bootstrap para cambiar de repositorio ni para desplegar una nueva imagen.

```bash
CONTEXTO=kind-laboratorio-local
bash backend/k8s/awx-tls-lab/bootstrap-tls.sh "$CONTEXTO"
kubectl --context "$CONTEXTO" apply -k backend/k8s/awx-tls-lab
kubectl --context "$CONTEXTO" -n awx rollout status deploy/awx-tls
```

El bootstrap requiere OpenSSL 3 y no reemplaza certificados existentes. El
certificado del proxy dura 90 días. Planifica la renovación antes de su
vencimiento. No subas claves privadas a Git.

## Token desde Vault

Usa una cuenta de servicio de AWX con permiso de ejecución limitado a la
plantilla y permiso para leer sus jobs. Si el token está en Vault KV en
`secret/inventory/awx`, transfiérelo desde una terminal autenticada:

```bash
vault kv get -mount=secret -field=token inventory/awx | \
  bash backend/k8s/overlays/argocd-lab-awx/sync-token.sh "$CONTEXTO" --stdin
```

También se puede ejecutar el script sin `--stdin` y pegar el valor en el prompt
oculto. Vault es la fuente; Kubernetes conserva una copia en `inventory-awx` y
Flask la lee de `/run/awx/token`. Repite la transferencia y recrea el pod del
backend al rotar el token. El GitOps no guarda su valor.

La aplicación del backend usa `backend/k8s/overlays/argocd-lab-awx`. El overlay
habilita AWX y monta el token y la CA: no contiene una lista de servidores.
El playbook de AWX es quien autoriza los destinos. Para ver el contrato de
diagnóstico, consulta la [documentación del backend](https://github.com/YampierPonceV/gestion-recursos-backend/blob/main/docs/awx-discovery.md).

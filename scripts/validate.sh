#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
originals="${1:-}"

tmp="$(mktemp -d)"
trap 'rm -f -- "$tmp"/{original,new}.yaml; rmdir -- "$tmp"' EXIT

check() {
  local path="$1" original="${2:-}"
  kubectl kustomize "$root/$path" > "$tmp/new.yaml"
  if [[ -n "$originals" && -n "$original" ]]; then
    kubectl kustomize "$originals/$original" > "$tmp/original.yaml"
    diff -u "$tmp/original.yaml" "$tmp/new.yaml"
  fi
  printf 'OK %s\n' "$path"
}

check argocd
check backend/k8s gestion-recursos-backend/k8s
check backend/k8s/overlays/lab gestion-recursos-backend/k8s/overlays/lab
check backend/k8s/overlays/argocd-lab gestion-recursos-backend/k8s/overlays/argocd-lab
check backend/k8s/overlays/argocd-lab-awx gestion-recursos-backend/k8s/overlays/argocd-lab-awx
check backend/k8s/awx-tls-lab gestion-recursos-backend/k8s/awx-tls-lab
check frontend/k8s/lab gestion-recursos-frontend/k8s/lab
check frontend/k8s/overlays/argocd-lab gestion-recursos-frontend/k8s/overlays/argocd-lab

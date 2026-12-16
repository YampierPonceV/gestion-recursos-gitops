#!/usr/bin/env bash
set +x
set -euo pipefail

context="${1:-}"
if [[ "$context" != kind-laboratorio-local || $# -gt 2 ]]; then
  printf 'Uso: bash %s kind-laboratorio-local [--stdin]\n' "$0" >&2
  exit 1
fi

case "${2:-}" in
  --stdin)
    token="$(cat)"
    ;;
  "")
    IFS= read -rs -p 'Token AWX guardado en Vault: ' token
    printf '\n' >&2
    ;;
  *)
    printf 'Opción no reconocida: %s\n' "$2" >&2
    exit 1
    ;;
esac
if [[ -z "$token" || "$token" =~ [[:space:]] ]]; then
  printf 'El token está vacío o contiene espacios. No se cambió el Secret.\n' >&2
  exit 1
fi

printf '%s' "$token" | \
  kubectl --context "$context" -n inventory-lab create secret generic inventory-awx \
    --from-file=token=/dev/stdin --dry-run=client -o yaml | \
  kubectl --context "$context" -n inventory-lab apply --server-side \
    --field-manager=inventory-awx-token -f -
unset token

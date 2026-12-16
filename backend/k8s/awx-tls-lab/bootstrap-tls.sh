#!/usr/bin/env bash
set -euo pipefail
umask 077

context="${1:-}"
if [[ "$context" != kind-laboratorio-local ]]; then
  printf 'Uso: bash %s kind-laboratorio-local\n' "$0" >&2
  exit 1
fi

kubectl --context "$context" get namespace awx inventory-lab -o name
tls_exists="$(kubectl --context "$context" -n awx get secret awx-tls-server --ignore-not-found -o name)"
ca_exists="$(kubectl --context "$context" -n inventory-lab get configmap inventory-awx-ca --ignore-not-found -o name)"
if [[ -n "$tls_exists" || -n "$ca_exists" ]]; then
  printf 'Ya existe el Secret TLS o la ConfigMap de CA. No se reemplazó nada.\n' >&2
  exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -f -- "$tmp/ca.key" "$tmp/ca.crt" "$tmp/ca.srl" "$tmp/tls.key" "$tmp/tls.csr" "$tmp/tls.crt" "$tmp/tls.ext"; rmdir -- "$tmp"' EXIT
host=awx-tls.awx.svc.cluster.local

openssl req -x509 -newkey rsa:3072 -sha256 -noenc -days 365 \
  -subj '/CN=Nexo CA AWX laboratorio' \
  -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign' \
  -keyout "$tmp/ca.key" -out "$tmp/ca.crt"
openssl req -new -newkey rsa:2048 -sha256 -noenc \
  -subj "/CN=$host" -keyout "$tmp/tls.key" -out "$tmp/tls.csr"
printf 'subjectAltName=DNS:%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n' \
  "$host" > "$tmp/tls.ext"
openssl x509 -req -sha256 -days 90 -in "$tmp/tls.csr" \
  -CA "$tmp/ca.crt" -CAkey "$tmp/ca.key" -CAcreateserial \
  -extfile "$tmp/tls.ext" -out "$tmp/tls.crt"
openssl verify -verify_hostname "$host" -CAfile "$tmp/ca.crt" "$tmp/tls.crt"

kubectl --context "$context" -n awx create secret tls awx-tls-server \
  --cert="$tmp/tls.crt" --key="$tmp/tls.key"
kubectl --context "$context" -n inventory-lab create configmap inventory-awx-ca \
  --from-file=ca.crt="$tmp/ca.crt"

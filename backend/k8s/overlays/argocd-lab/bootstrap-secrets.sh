#!/usr/bin/env bash
set -euo pipefail

context="${1:?Uso: bash bootstrap-secrets.sh CONTEXTO_KIND}"
if [[ "$context" != kind-* ]]; then
    echo "El bootstrap es solo para un contexto de Kind." >&2
    exit 1
fi

kube=(kubectl --context "$context")
namespace=inventory-lab
if [[ -z "$("${kube[@]}" get namespace "$namespace" --ignore-not-found -o name)" ]]; then
    "${kube[@]}" create namespace "$namespace"
fi

kube+=(-n "$namespace")
existing=$("${kube[@]}" get secret inventory-api inventory-migrate inventory-postgres \
    inventory-redis --ignore-not-found -o name)
pvc=$("${kube[@]}" get pvc data-inventory-postgres-0 --ignore-not-found -o name)
if [[ -n "$existing" || -n "$pvc" ]]; then
    echo "Ya hay secretos o datos del laboratorio. No se reemplazaron las credenciales." >&2
    exit 1
fi

umask 077
dir=$(mktemp -d)
trap 'rm -f "$dir"/{postgres,redis,api,migrate}.env; rmdir "$dir"' EXIT
admin=$(openssl rand -hex 32)
api=$(openssl rand -hex 32)
migrate=$(openssl rand -hex 32)
redis=$(openssl rand -hex 32)
jwt=$(openssl rand -hex 32)

printf 'POSTGRES_PASSWORD=%s\nINVENTORY_API_PASSWORD=%s\nINVENTORY_MIGRATE_PASSWORD=%s\n' \
    "$admin" "$api" "$migrate" > "$dir/postgres.env"
printf 'REDIS_PASSWORD=%s\n' "$redis" > "$dir/redis.env"
printf 'DATABASE_URL=postgresql+psycopg2://inventory_api:%s@inventory-postgres:5432/inventory_db\n' \
    "$api" > "$dir/api.env"
printf 'RATELIMIT_STORAGE_URI=redis://:%s@inventory-redis:6379/0\nJWT_SECRET_KEY=%s\n' \
    "$redis" "$jwt" >> "$dir/api.env"
printf 'DATABASE_URL=postgresql+psycopg2://inventory_migrate:%s@inventory-postgres:5432/inventory_db\n' \
    "$migrate" > "$dir/migrate.env"

for name in postgres redis api migrate; do
    "${kube[@]}" create secret generic "inventory-$name" --from-env-file="$dir/$name.env"
done

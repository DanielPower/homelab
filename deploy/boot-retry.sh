#!/usr/bin/env bash
# Start containers that Docker failed to start at boot (e.g. NFS volume mounts
# failing because the NAS is still booting). Docker's restart policy never
# retries these: it only applies to containers that ran and then exited.
#
# A container is retried when its restart policy is always/unless-stopped, it
# is exited, and it has a start error recorded. Containers stopped on purpose
# have no start error, so they are left alone.
#
# Runs once per boot from deploy/boot-retry.service.
set -uo pipefail

TIMEOUT=${BOOT_RETRY_TIMEOUT:-2700}   # give up after 45 minutes
INTERVAL=${BOOT_RETRY_INTERVAL:-30}

deadline=$((SECONDS + TIMEOUT))

failed_containers() {
  local ids
  ids=$(docker ps -aq --filter status=exited) || return 1
  [ -n "$ids" ] || return 0
  # shellcheck disable=SC2086
  docker inspect -f '{{.Name}} {{.HostConfig.RestartPolicy.Name}} {{if .State.Error}}error{{end}}' $ids \
    | awk '($2 == "always" || $2 == "unless-stopped") && $3 == "error" { sub(/^\//, "", $1); print $1 }'
}

until docker info >/dev/null 2>&1; do
  ((SECONDS < deadline)) || { echo "docker never became available"; exit 1; }
  sleep "$INTERVAL"
done

while :; do
  if ! pending=$(failed_containers); then
    echo "could not list containers"
  elif [ -z "$pending" ]; then
    echo "no containers waiting to start"
    exit 0
  else
    for name in $pending; do
      if docker start "$name" >/dev/null 2>&1; then
        echo "$name: started"
      else
        echo "$name: still failing"
      fi
    done
  fi

  ((SECONDS < deadline)) || { echo "gave up; still failing: $(failed_containers | xargs)"; exit 1; }
  sleep "$INTERVAL"
done

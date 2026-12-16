#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

# With --image, test the exact prebuilt image that will be scanned/published.
# With no arguments, build the public placeholder for a local smoke test.
if [[ $# -eq 0 ]]; then
  image="tf-example-web:check"
  docker build -t "$image" app
elif [[ $# -eq 2 && "$1" == "--image" ]]; then
  image="$2"
  docker image inspect "$image" >/dev/null
else
  echo "Usage: bash scripts/check-web.sh [--image IMAGE]" >&2
  exit 2
fi
container_id="$(docker run -d --read-only --tmpfs /tmp:rw,noexec,nosuid,size=16m,mode=1777 \
  --cap-drop=ALL --security-opt=no-new-privileges:true \
  -p 127.0.0.1::8080 "$image")"
trap 'docker rm -f "$container_id" >/dev/null' EXIT

port="$(docker port "$container_id" 8080/tcp)"
base_url="http://${port}"
ready=false
for _ in {1..30}; do
  if curl --silent --fail "${base_url}/healthz" >/dev/null; then
    ready=true
    break
  fi
  sleep 1
done
if [[ "$ready" != true ]]; then
  docker logs "$container_id"
  echo "Web container did not become ready." >&2
  exit 1
fi

curl --silent --show-error --fail "${base_url}/" | grep -q 'Resume container demo'
[[ "$(curl --silent --show-error --fail "${base_url}/healthz")" == "ok" ]]
[[ "$(curl --silent --output /dev/null --write-out '%{http_code}' "${base_url}/missing")" == "404" ]]
[[ "$(docker exec "$container_id" id -u)" != "0" ]]
curl --silent --show-error --fail --head "${base_url}/" | grep -qi '^Content-Security-Policy:'
echo "Public-page, health, 404, non-root user, and response-header checks passed."

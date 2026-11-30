#!/bin/sh
set -eu

image=${1:-docker-frpc-compat-test:0.72.0}
config=$(mktemp)
container=
cleanup() {
    if [ -n "$container" ]; then
        docker rm -f "$container" >/dev/null
    fi
    rm -f "$config"
}
trap cleanup EXIT

token="frpc-compat-$$"
container=$(docker run -d --rm --entrypoint sleep \
    --label "frpc.compatibility.test=$token" \
    --label frp.enabled=true \
    --label frp.notify_email=test@example.com \
    --label frp.18080=tcp \
    --label frp.18080.encryption=true \
    --label frp.18081=stcp \
    --label frp.18081.secret=test-secret \
    --label frp.18082=http \
    --label frp.18082.http.domains=example.com \
    --label frp.18082.http.locations=/ \
    --label frp.18082.http.rewrite=backend.example.com \
    --label frp.18082.http.username=user \
    --label frp.18082.http.password=password \
    --label frp.18083=stcp \
    --label frp.18083.secret=test-secret \
    --label frp.18083.health_check=false \
    --expose 18080 --expose 18081 --expose 18082 --expose 18083 \
    "$image" 300)

docker run --rm --entrypoint docker-gen \
    -v /var/run/docker.sock:/var/run/docker.sock:ro \
    -e FRPC_NETWORK=bridge -e FRPC_LOGFILE=/tmp/frpc.log \
    "$image" -container-filter "label=frpc.compatibility.test=$token" \
    /etc/frpc.toml.tpl > "$config"

test "$(grep -c '^\[\[proxies\]\]' "$config")" -eq 4
test "$(grep -c '^healthCheck.type = "tcp"$' "$config")" -eq 2
docker run --rm --entrypoint frpc -v "$config:/tmp/frpc-test.toml:ro" \
    "$image" verify -c /tmp/frpc-test.toml

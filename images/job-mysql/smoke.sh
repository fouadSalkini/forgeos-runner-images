#!/bin/sh
# Builds the image and runs the server as the daemon does (JobMysqlImageTest keeps the options equal to
# DockerRunBuilder's), offline, then checks.sh inside it. With an argument it checks that pushed image, by digest only.
# Run it once per platform: RUNNER_PLATFORM=linux/amd64 for the amd64 runner.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
sh -n "$here/job-mysql-start"
sh -n "$here/checks.sh"
if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
    printf '%s\n' 'Docker unavailable to this user; syntax checks passed, image build and smoke skipped.' >&2
    exit 1
fi
image=${1:-job-mysql:local}
platform=${RUNNER_PLATFORM:-linux/arm64}
case "$image" in
    job-mysql:local) docker build --platform "$platform" -t "$image" "$here" ;;
    *@sha256:*) docker pull --platform "$platform" "$image" ;;
    *) printf '%s\n' 'Name the pushed image by its digest: <repository>@sha256:<index digest>' >&2; exit 2 ;;
esac
name=job-mysql-smoke-$$
trap 'docker rm --force --volumes "$name" >/dev/null 2>&1 || true' EXIT
docker run --detach --platform "$platform" --name "$name" --user 1000:1000 --cap-drop ALL --security-opt no-new-privileges --read-only \
    --tmpfs /tmp:rw,nosuid,nodev,noexec,size=128m \
    --tmpfs /run/mysqld:rw,nosuid,nodev,noexec,size=1m,uid=1000,gid=1000,mode=0700 \
    --tmpfs /var/lib/mysql:rw,nosuid,nodev,noexec,size=512m,uid=1000,gid=1000,mode=0700 \
    --memory 1073741824 --memory-swap 1073741824 --pids-limit 256 --ulimit core=0 --init --network none \
    --env MYSQL_DATABASE=forgeos_test --env MYSQL_USER=forgeos --env MYSQL_PASSWORD=forgeos --env MYSQL_RANDOM_ROOT_PASSWORD=yes \
    "$image" mysqld --bind-address=127.0.0.1 --port=3306 --mysqlx=OFF --secure-file-priv=NULL --skip-log-bin \
    --performance-schema=OFF --innodb-buffer-pool-size=64M --innodb-redo-log-capacity=32M --innodb-doublewrite=OFF \
    --innodb-flush-log-at-trx-commit=0 --innodb-flush-method=fsync --innodb-use-native-aio=OFF
docker exec --interactive --user 1000:1000 "$name" /bin/sh -s < "$here/checks.sh" || { docker logs "$name" >&2; exit 1; }
if docker logs "$name" 2>&1 | grep -qiE 'generated( root)? password'; then echo "the log has root's password" >&2; exit 1; fi

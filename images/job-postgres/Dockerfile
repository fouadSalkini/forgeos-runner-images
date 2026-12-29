# job-postgres: the throwaway PostgreSQL 17 server with PostGIS and pgvector that the runner daemon starts beside a job whose
# profile selects `postgres` (deploy/runner/README.md, "PostgreSQL for a job", also for building and publishing it). It is
# never a job's own image. Its digest is RunnerToolchain::POSTGRES_IMAGE_DIGEST. The official postgis/postgis image has no
# arm64 build and no pgvector; the PGDG packages exist for both amd64 and arm64.
# Same Ubuntu 24.04 multi-platform index digest as ../laravel-node22 and ../forgeos-web.
FROM docker.io/library/ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b

ENV DEBIAN_FRONTEND=noninteractive
# PGDG's signing key is checked by its fingerprint and must be the only key in the file; the packages themselves are resolved at build time, as in
# ../forgeos-self. policy-rc.d and createcluster.conf keep the install from starting or creating a server.
# en_US.UTF-8 is the official postgres image's locale, so text sorts as in most projects' own CI.
RUN set -eu; \
    printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d; chmod 0755 /usr/sbin/policy-rc.d; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates curl gnupg locales; \
    localedef -i en_US -f UTF-8 en_US.UTF-8; \
    curl -fsSLo /usr/share/keyrings/postgresql.asc https://www.postgresql.org/media/keys/ACCC4CF8.asc; \
    gpg --show-keys --with-colons /usr/share/keyrings/postgresql.asc | grep -q '^fpr:::::::::B97B0AFCAA1A47F044F244A07FCC7D46ACCC4CF8:$'; \
    [ "$(gpg --show-keys --with-colons /usr/share/keyrings/postgresql.asc | grep -c '^pub:')" = 1 ]; \
    chmod 0644 /usr/share/keyrings/postgresql.asc; \
    echo 'deb [signed-by=/usr/share/keyrings/postgresql.asc] https://apt.postgresql.org/pub/repos/apt noble-pgdg main' > /etc/apt/sources.list.d/pgdg.list; \
    mkdir -p /etc/postgresql-common; \
    printf 'create_main_cluster = false\n' > /etc/postgresql-common/createcluster.conf; \
    apt-get update; \
    apt-get install -y --no-install-recommends postgresql-17 postgresql-client-17 \
        postgresql-17-postgis-3 postgresql-17-postgis-3-scripts postgresql-17-pgvector; \
    rm -rf /var/lib/apt/lists/*

# The daemon runs it as uid 1000 with a read-only root: every path it writes is a tmpfs of that user's.
RUN userdel -r ubuntu \
    && groupadd --gid 1000 build \
    && useradd --uid 1000 --gid 1000 --home-dir /nonexistent --no-create-home --shell /usr/sbin/nologin build
COPY --chown=root:root --chmod=0755 job-postgres-start /usr/local/bin/job-postgres-start

# Strip SUID/SGID bits from base image binaries for defense-in-depth alongside --cap-drop ALL and no-new-privileges.
RUN find / -xdev -perm /6000 -type f -exec chmod a-s {} +

ENV LANG=en_US.UTF-8 PGDATA=/var/lib/postgresql/data PATH=/usr/lib/postgresql/17/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
USER 1000:1000
WORKDIR /
ENTRYPOINT ["/usr/local/bin/job-postgres-start"]

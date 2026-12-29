# Run by smoke.sh inside the running container: what a job may and may not do on its server.
set -eu
export PGCONNECT_TIMEOUT=2 PGPASSWORD=forgeos
job() { psql --no-psqlrc --no-password --quiet --tuples-only --no-align --set=ON_ERROR_STOP=1 --host=127.0.0.1 --port=5432 --username=forgeos "$@"; }
i=0
until job --command='SELECT 1' forgeos_test >/dev/null 2>&1; do i=$((i+1)); [ "$i" -lt 50 ] || { echo 'the server is not ready' >&2; exit 1; }; sleep 1; done
echo "ready after $i s"

[ "$(job --command='SHOW server_version_num' forgeos_test | cut -c1-2)" = 17 ]
[ "$(job --command='SHOW listen_addresses' forgeos_test)" = 127.0.0.1 ]
[ "$(job --command='SHOW is_superuser' forgeos_test)" = off ]
job --command="SELECT extname, extversion FROM pg_extension WHERE extname IN ('postgis', 'vector') ORDER BY 1" forgeos_test

# A first migration as projects write it, and an extension the job's user may create itself.
job forgeos_test <<'SQL'
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE TABLE places (id bigserial PRIMARY KEY, spot geography(Point, 4326), embedding vector(3));
INSERT INTO places (spot, embedding) VALUES (ST_Point(-46.6, -23.5)::geography, '[1,2,3]');
SQL
[ "$(job --command="SELECT count(*) FROM places WHERE ST_DWithin(spot, ST_Point(-46.6, -23.5)::geography, 10) AND embedding <-> '[1,2,3]' = 0" forgeos_test)" = 1 ]

# A parallel test run's own database has both extensions too.
job --command='CREATE DATABASE forgeos_test_test_1' forgeos_test
[ "$(job --command="SELECT count(*) FROM pg_extension WHERE extname IN ('postgis', 'vector')" forgeos_test_test_1)" = 2 ]

# No superuser login without its password, over TCP or the socket, and no program or server file for the job's user.
for host in 127.0.0.1 /run/postgresql; do
    if psql --no-psqlrc --no-password --host="$host" --username=postgres --command='SELECT 1' postgres >/dev/null 2>&1; then echo "superuser login with the job's password over $host" >&2; exit 1; fi
    if (unset PGPASSWORD; psql --no-psqlrc --no-password --host="$host" --username=postgres --command='SELECT 1' postgres) >/dev/null 2>&1; then echo "superuser login without a password over $host" >&2; exit 1; fi
done
if job --command="COPY places (id) FROM PROGRAM 'id'" forgeos_test >/dev/null 2>&1; then echo 'the job user runs programs' >&2; exit 1; fi
echo 'job-postgres image checks passed'

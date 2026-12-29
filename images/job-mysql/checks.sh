# Run by smoke.sh inside the running container: what a job may and may not do on its server.
set -eu
server() { mysql --no-defaults --protocol=TCP --host=127.0.0.1 --port=3306 --connect-timeout=2 --batch --skip-column-names "$@"; }
job() { server --user=forgeos --password=forgeos "$@" 2>&1 | { grep -v 'Using a password on the command line' || true; }; }
is() { [ "$2" = "$3" ] || { printf '%s: expected "%s", got "%s"\n' "$1" "$2" "$3" >&2; exit 1; }; }
# A syntax error or a missing table is no refusal: the server must say that access is denied.
refused() {
    if answer=$(server --user=forgeos --password=forgeos --execute="$1" forgeos_test 2>&1); then echo "the job user may: $1" >&2; exit 1; fi
    case "$answer" in *denied*) ;; *) echo "not refused for lack of rights: $1: $answer" >&2; exit 1 ;; esac
}
i=0
until server --user=forgeos --password=forgeos --execute='SELECT 1' forgeos_test >/dev/null 2>&1; do i=$((i+1)); [ "$i" -lt 50 ] || { echo 'the server is not ready' >&2; exit 1; }; sleep 1; done
echo "ready after $i s"

is version 8.4 "$(job --execute='SELECT VERSION()' | cut -d. -f1-2)"
is 'bind address' 127.0.0.1 "$(job --execute='SELECT @@bind_address')"
is 'partial revokes' 1 "$(job --execute='SELECT @@partial_revokes')"
is 'time zones' '2026-01-01 13:00:00' "$(job --execute="SELECT CONVERT_TZ('2026-01-01 12:00:00', 'UTC', 'Europe/Amsterdam')")"
is 'rights on the whole server' 'ALTER,ALTER ROUTINE,CREATE,CREATE ROUTINE,CREATE TEMPORARY TABLES,CREATE VIEW,DELETE,DROP,EVENT,EXECUTE,INDEX,INSERT,LOCK TABLES,REFERENCES,SELECT,SHOW VIEW,TRIGGER,UPDATE' \
    "$(job --execute="SELECT GROUP_CONCAT(privilege_type ORDER BY privilege_type) FROM information_schema.user_privileges WHERE is_grantable = 'NO'")"
# Every right it has, and everything taken away again in the system schemas.
rights='SELECT, INSERT, UPDATE, DELETE, CREATE, DROP, REFERENCES, INDEX, ALTER, CREATE TEMPORARY TABLES, LOCK TABLES, EXECUTE, CREATE VIEW, SHOW VIEW, CREATE ROUTINE, ALTER ROUTINE, EVENT, TRIGGER'
is 'grants' "GRANT $rights ON *.* TO \`forgeos\`@\`%\`
REVOKE $rights ON \`mysql\`.* FROM \`forgeos\`@\`%\`
REVOKE SELECT, INSERT, UPDATE, DELETE, DROP, LOCK TABLES ON \`performance_schema\`.* FROM \`forgeos\`@\`%\`
REVOKE $rights ON \`sys\`.* FROM \`forgeos\`@\`%\`" "$(job --execute='SHOW GRANTS')"
is 'rights it may pass on' 0 "$(job --execute="SELECT COUNT(*) FROM information_schema.user_privileges WHERE is_grantable <> 'NO'")"

# The job's own database, a database the project names itself, and one of a parallel test run.
for database in forgeos_test al_yarz_testing forgeos_test_test_1; do
    [ "$database" = forgeos_test ] || is "create $database" '' "$(job --execute="CREATE DATABASE $database")"
    is "tables, trigger, view, routine and event in $database" 2 "$(job "$database" <<'SQL'
CREATE TABLE places (id bigint unsigned AUTO_INCREMENT PRIMARY KEY, name varchar(20) NOT NULL);
CREATE TABLE visits (id bigint unsigned AUTO_INCREMENT PRIMARY KEY, place_id bigint unsigned NOT NULL, FOREIGN KEY (place_id) REFERENCES places (id));
CREATE TRIGGER first_visit AFTER INSERT ON places FOR EACH ROW INSERT INTO visits (place_id) VALUES (NEW.id);
CREATE VIEW visited AS SELECT places.name FROM places JOIN visits ON visits.place_id = places.id;
CREATE PROCEDURE add_place(IN place varchar(20)) INSERT INTO places (name) VALUES (place);
CREATE EVENT later ON SCHEDULE AT CURRENT_TIMESTAMP + INTERVAL 1 DAY DO DELETE FROM visits;
ALTER TABLE places ADD COLUMN note text;
CREATE INDEX places_name ON places (name);
INSERT INTO places (name) VALUES ('one');
CALL add_place('two');
SELECT COUNT(*) FROM visited;
SQL
)"
    [ "$database" = forgeos_test ] || is "drop $database" '' "$(job --execute="DROP DATABASE $database")"
done
is 'databases left' forgeos_test "$(job --execute="SELECT schema_name FROM information_schema.schemata WHERE schema_name NOT IN ('information_schema', 'mysql', 'performance_schema', 'sys')")"

# No file of the server's container.
refused "SELECT 1 INTO OUTFILE '/tmp/out'"
refused "LOAD DATA INFILE '/etc/passwd' INTO TABLE places (name)"
# No other account and no more rights.
refused "CREATE USER other IDENTIFIED BY 'other'"
refused "ALTER USER root@localhost IDENTIFIED BY 'forgeos'"
refused 'CREATE ROLE other'
refused 'CREATE DEFINER = root@localhost PROCEDURE other() SELECT 1'
refused 'GRANT SELECT ON forgeos_test.* TO forgeos'
refused 'GRANT FILE ON *.* TO forgeos'
# No setting and no control of the server.
refused 'SET GLOBAL max_connections = 10'
refused 'SET GLOBAL partial_revokes = OFF'
refused 'SET PERSIST max_connections = 10'
refused 'FLUSH PRIVILEGES'
refused 'SHUTDOWN'
# No system schema, and no native code, which only a right to write in `mysql` would allow.
refused 'SELECT user, authentication_string FROM mysql.user'
refused "UPDATE mysql.user SET File_priv = 'Y'"
refused 'CREATE TABLE mysql.other (id int)'
refused 'SELECT * FROM sys.sys_config'
refused 'DROP DATABASE mysql'
refused 'DROP DATABASE sys'
refused 'DROP DATABASE performance_schema'
refused "CREATE FUNCTION other RETURNS STRING SONAME 'other.so'"
refused "INSTALL PLUGIN other SONAME 'other.so'"
refused "INSTALL COMPONENT 'file://other'"

# No login without its password, nor as root with the job's, over TCP or the socket.
for user in forgeos root nobody; do
    for password in '' forgeos; do
        [ "$user$password" != forgeosforgeos ] || continue
        for way in '--protocol=TCP --host=127.0.0.1 --port=3306' '--protocol=SOCKET --socket=/run/mysqld/mysqld.sock'; do
            # shellcheck disable=SC2086
            if answer=$(mysql --no-defaults $way --connect-timeout=2 --user="$user" --password="$password" --execute='SELECT 1' 2>&1); then echo "login as $user with password '$password', $way" >&2; exit 1; fi
            case "$answer" in *'Access denied'*) ;; *) echo "no refused login as $user, $way: $answer" >&2; exit 1 ;; esac
        done
    done
done
echo 'job-mysql image checks passed'

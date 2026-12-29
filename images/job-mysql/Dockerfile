# job-mysql: the throwaway MySQL 8.4 server that the runner daemon starts beside a job whose profile selects `mysql`
# (deploy/runner/README.md, "MySQL for a job", also for building and publishing it). It is never a job's own image. It is the
# official image with another start script: that image can give its user rights on one database only, and prints root's
# password. Once published, its digest goes in DockerRunBuilder::MYSQL_IMAGE_DIGESTS.
# The multi-platform index (linux/amd64 and linux/arm64) of docker.io/library/mysql:8.4.13.
FROM docker.io/library/mysql@sha256:40cbe63f35f4ebcf8261d4bf3eceabce8a7d0043fef38b36315206a0c91a60ea

COPY --chown=root:root --chmod=0755 job-mysql-start /usr/local/bin/job-mysql-start

# Strip SUID/SGID bits from base image binaries for defense-in-depth alongside --cap-drop ALL and no-new-privileges.
RUN find / -xdev -perm /6000 -type f -exec chmod a-s {} +

# The daemon runs it as uid 1000 with a read-only root: every path it writes is a tmpfs of that user's.
USER 1000:1000
WORKDIR /
ENTRYPOINT ["/usr/local/bin/job-mysql-start"]

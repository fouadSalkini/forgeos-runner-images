# ForgeOS runner images

Build images for the ForgeOS isolated build runner. Each image is built and published by GitHub Actions to `ghcr.io/fouadsalkini/forgeos-runner-<name>` (temporary home until the wecansync organisation can run Actions), tagged with the commit SHA. The runner pins images by digest only.

| Image | Contents |
|---|---|
| `laravel-php84` | Official `php:8.4-cli-bookworm` (pinned) with the extensions Laravel apps commonly need (intl, pcntl, pdo_pgsql, pgsql, gd, zip, bcmath, …), Composer 2.8 (pinned), git and unzip. Runs as uid/gid 1000 with `HOME=/home/build`. |

No secrets live here. How the runner admits an image is documented in the ForgeOS repository (`deploy/runner/README.md`).

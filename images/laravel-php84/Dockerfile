# Official PHP multi-platform index, resolved from Docker Hub on 2026-10-19.
FROM docker.io/library/php:8.4-cli-bookworm@sha256:836ac6c672d1372a47c8fd61b625015bd07760f493fb2eaab2087636498a2b4b AS extensions

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        libfreetype6-dev \
        libgmp-dev \
        libicu-dev \
        libjpeg62-turbo-dev \
        libmagickwand-dev \
        libpng-dev \
        libpq-dev \
        libsasl2-dev \
        libssl-dev \
        libwebp-dev \
        libzip-dev; \
    docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp; \
    docker-php-ext-install -j"$(nproc)" \
        bcmath exif ftp gd gmp intl pcntl pdo_pgsql pgsql sockets zip; \
    # Also cover ext-* in locked dependencies' own require-dev, not just install requirements.
    pecl install imagick-3.8.1 mongodb-2.5.5 pcov-1.0.12 redis-6.3.0 xdebug-3.5.3 </dev/null; \
    docker-php-ext-enable imagick mongodb pcov redis xdebug; \
    rm -rf /tmp/pear /var/lib/apt/lists/*

FROM docker.io/library/php:8.4-cli-bookworm@sha256:836ac6c672d1372a47c8fd61b625015bd07760f493fb2eaab2087636498a2b4b

COPY --from=extensions /usr/local/lib/php/extensions/ /usr/local/lib/php/extensions/
COPY --from=extensions /usr/local/etc/php/conf.d/ /usr/local/etc/php/conf.d/
COPY --from=docker.io/library/composer:2.8@sha256:5248900ab8b5f7f880c2d62180e40960cd87f60149ec9a1abfd62ac72a02577c /usr/bin/composer /usr/bin/composer

# PHP's Debian base includes PHPIZE_DEPS: remove those too, not just this build's -dev packages.
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        git \
        libfreetype6 \
        libgmp10 \
        libicu72 \
        libjpeg62-turbo \
        libmagickwand-6.q16-6 \
        libpng16-16 \
        libpq5 \
        libsasl2-2 \
        libssl3 \
        libwebp7 \
        libzip4 \
        unzip; \
    apt-get purge -y --auto-remove -o APT::AutoRemove::RecommendsImportant=false \
        $PHPIZE_DEPS libc6-dev; \
    rm -rf /var/lib/apt/lists/* /usr/src/php.tar.xz \
        /usr/local/include/php /usr/local/lib/php/build; \
    groupadd --gid 1000 build; \
    useradd --uid 1000 --gid build --create-home --home-dir /home/build --shell /bin/sh --no-log-init build; \
    mkdir -p /workspace; \
    chown build:build /workspace; \
    printf '%s\n' 'pcov.enabled=0' > /usr/local/etc/php/conf.d/zz-forgeos-build.ini

# Both writable locations are tmpfs mounts supplied by DockerRunBuilder, never the root filesystem.
ENV HOME=/home/build \
    COMPOSER_HOME=/home/build/.composer \
    XDEBUG_MODE=off

USER 1000:1000
WORKDIR /workspace

# Clear php's inherited entrypoint: the daemon keeps the container alive, then uses /bin/sh -c via exec.
ENTRYPOINT []
CMD ["sleep", "infinity"]

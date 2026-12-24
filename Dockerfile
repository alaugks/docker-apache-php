FROM php:8.6.1-apache@sha256:2d32fba858407e43fb6693f2c90054dede2f4277c74380910c4482f4091491ac AS base

SHELL ["/bin/bash", "-c"]

########################################################################################################################
# > Global + PHP
########################################################################################################################

### System packages (git, acl, composer, zip, imagick, gd, intl)
RUN apt-get --allow-releaseinfo-change update --fix-missing \
    && apt-get install -y --no-install-recommends \
        git \
        acl \
        libzip-dev \
        zip \
        unzip \
        imagemagick \
        libmagickwand-dev \
        libwebp-dev \
        webp \
        libfreetype6-dev \
        libjpeg62-turbo-dev \
        libpng-dev \
        zlib1g-dev \
        libicu-dev \
        libonig-dev \
    && rm -rf /var/lib/apt/lists/*

### COMPOSER
RUN curl -fsSL -o /usr/local/bin/composer https://raw.githubusercontent.com/composer/getcomposer.org/ef2ebcfdd80b3ca949aafa5c0e8d281755ab2442/web/download/2.10.3/composer.phar \
    && chmod +x /usr/local/bin/composer

### PIE (PHP Installer for Extensions, replaces PECL which is not part of the PHP 8.6 image)
RUN curl -fsSL -o /usr/local/bin/pie https://github.com/php/pie/releases/download/1.6.4/pie.phar \
    && echo "16e87b4e3870dc3045690afaf0b6833dab4af23b418cebd121aedb96ffe1946d  /usr/local/bin/pie" | sha256sum -c - \
    && chmod +x /usr/local/bin/pie

### PHP extensions (zip, pdo, pdo_mysql, mysqli, gd, intl, exif, mbstring)
### mbstring is no longer part of the php:8.6 base image.
### TODO: imagick and redis are missing, no stable release supports PHP 8.6 yet. Install with `pie install` once available.
RUN docker-php-ext-configure gd --with-jpeg --with-webp \
    && docker-php-ext-install -j"$(nproc)" \
        zip \
        pdo \
        pdo_mysql \
        mysqli \
        gd \
        intl \
        exif \
        mbstring

########################################################################################################################
# < Global + PHP
########################################################################################################################


########################################################################################################################
# > Apache
########################################################################################################################

COPY 000-default.conf /etc/apache2/sites-available

### MODULES
RUN a2enmod rewrite

########################################################################################################################
# < Apache
########################################################################################################################

EXPOSE 80

WORKDIR /var/www/app

# Ensure Apache runs as www-data (already default in base image, but explicit here)
ENV APACHE_RUN_USER=www-data
ENV APACHE_RUN_GROUP=www-data

COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["apache2-foreground"]

########################################################################################################################
# > Target: xdebug (development)
########################################################################################################################

FROM base AS xdebug

RUN touch /tmp/xdebug.log \
    && chown www-data:www-data /tmp/xdebug.log \
    && chmod 755 /tmp/xdebug.log \
    && pie install --skip-enable-extension xdebug/xdebug:3.6.0alpha1 \
    && { \
        echo "zend_extension=$(find /usr/local/lib/php/extensions/ -name xdebug.so)"; \
        echo "xdebug.mode=debug,develop,coverage"; \
        echo "xdebug.client_host=host.docker.internal"; \
        echo "xdebug.start_with_request=yes"; \
        echo "xdebug.log=/tmp/xdebug.log"; \
    } > /usr/local/etc/php/conf.d/xdebug.ini \
    && rm -rf /root/.pie

########################################################################################################################
# < Target: xdebug
########################################################################################################################


########################################################################################################################
# > Target: production (default, last stage)
########################################################################################################################

FROM base AS production

########################################################################################################################
# < Target: production
########################################################################################################################

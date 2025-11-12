ARG COMPOSER_VERSION=2.8.11
FROM composer:${COMPOSER_VERSION} as composer
FROM surnet/alpine-wkhtmltopdf:3.21.3-0.12.6-small as wkhtmltopdf

FROM php:8.4-fpm-alpine3.21 as base

ENV TZ=America/La_Paz
ARG USERID=1000
RUN echo $USERID
# Create user with same permissions as host and some useful stuff
RUN adduser -u ${USERID} --disabled-password --gecos "" appuser && \
  mkdir /home/appuser/.ssh && \
  chown -R appuser:appuser /home/appuser/ && \
  echo "StrictHostKeyChecking no" >> /home/appuser/.ssh/config

# Install some global packages
RUN apk add --no-cache bash jq moreutils openssh rsync yq wget zip tzdata vim shadow

# Install GD
RUN set -ex \
  && apk add --no-cache freetype-dev libjpeg-turbo-dev libpng-dev libzip-dev zlib-dev autoconf build-base \
  && docker-php-ext-configure gd --enable-gd --with-freetype --with-jpeg \
  && docker-php-ext-install gd \
  && docker-php-ext-install zip

# Install Intl
RUN set -ex \
  && apk add icu-dev \
  && docker-php-ext-configure intl && docker-php-ext-install intl

# Install PostgreSQL
#RUN apk add --no-cache postgresql-dev
RUN set -ex \
  && apk --no-cache add postgresql-libs postgresql-dev \
  && docker-php-ext-install pgsql pdo_pgsql \
  && apk del postgresql-dev

# Install PCOV
RUN pecl install pcov && docker-php-ext-enable pcov

# Install opcache
RUN docker-php-ext-install opcache && \
  pecl install apcu && \
  docker-php-ext-enable apcu

# Install composer
COPY --from=composer /usr/bin/composer /usr/local/bin/composer

# Install needed packages and install wkhtmltopdf
RUN apk add --no-cache \
  libstdc++ \
  libx11 \
  libxrender \
  libxext \
  libssl3 \
  ca-certificates \
  fontconfig \
  freetype \
  ttf-dejavu \
  ttf-droid \
  ttf-freefont \
  ttf-liberation
COPY --from=wkhtmltopdf /bin/wkhtmltopdf /lib/libwkhtmltox* /bin/

COPY docker/php/php.ini /usr/local/etc/php/php.ini

USER root
RUN mkdir -p /appdata/www && \
  usermod -a -G www-data appuser && \
  usermod -a -G www-data root

WORKDIR /appdata/www
COPY . /appdata/www

RUN chown -R appuser:appuser /appdata

FROM base as dev
RUN curl -1sLf 'https://dl.cloudsmith.io/public/symfony/stable/setup.alpine.sh' | bash && \
  apk add symfony-cli

RUN apk add --no-cache git

# Config XDEBUG
RUN apk add --update linux-headers && \
  pecl install xdebug-3.4.7 && \
  docker-php-ext-enable xdebug && \
  sed -i 's/9000/3000/' /usr/local/etc/php-fpm.d/zz-docker.conf
# Config XDEBUG
COPY docker/php/xdebug.ini /usr/local/etc/php/conf.d/xdebug.ini
EXPOSE 3000

FROM base as preprod
RUN echo '> php composer istall preprod environment...' && \
  rm .env.prod .env.dist && \
  cp .env.preprod .env
EXPOSE 9000

FROM base as prod
RUN echo '> php composer install prod environment...' && \
  rm .env.preprod .env.dist && \
  cp .env.prod .env
EXPOSE 9000

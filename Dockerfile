# Stage 1: Build Frontend Assets (Debian slim + fresh npm install for Linux native Rollup binaries)
FROM node:20-slim AS frontend
WORKDIR /app
COPY package.json ./
RUN npm install --no-audit --no-fund
COPY resources ./resources
COPY vite.config.js tailwind.config.js postcss.config.js ./
RUN npm run build

# Stage 2: Production PHP + Apache Environment
FROM php:8.2-apache
WORKDIR /var/www/html

# Install required system packages and PHP extensions
RUN apt-get update && apt-get install -y \
    git \
    curl \
    libpng-dev \
    libonig-dev \
    libxml2-dev \
    libsqlite3-dev \
    zip \
    unzip \
    sqlite3 \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN docker-php-ext-install pdo pdo_sqlite mbstring exif pcntl bcmath gd

# Configure Apache DocumentRoot to Laravel's public directory and enable .htaccess rewrites
ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf && \
    sed -ri -e 's!/var/www/!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf && \
    sed -ri -e 's/AllowOverride None/AllowOverride All/g' /etc/apache2/apache2.conf && \
    echo "ServerName localhost" >> /etc/apache2/apache2.conf && \
    a2enmod rewrite headers

# Copy Composer from official image
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Copy application source code
COPY . .

# Copy Vite production build assets from Stage 1
COPY --from=frontend /app/public/build ./public/build

# Ensure writable directories and clean SQLite file inside the container
RUN mkdir -p database storage/framework/sessions storage/framework/views storage/framework/cache/data storage/logs bootstrap/cache public/storage/avatars public/storage/projects public/storage/resumes && \
    rm -f database/database.sqlite && \
    touch database/database.sqlite

# Install PHP composer dependencies cleanly
RUN composer install --no-dev --optimize-autoloader --no-interaction --no-progress

# Set permissions for Apache (www-data)
RUN chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache /var/www/html/database /var/www/html/public/storage && \
    chmod -R 775 /var/www/html/storage /var/www/html/bootstrap/cache /var/www/html/database /var/www/html/public/storage

# Copy entrypoint startup script (strip Windows CRLF line endings)
COPY docker-start.sh /usr/local/bin/docker-start.sh
RUN tr -d '\r' < /usr/local/bin/docker-start.sh > /usr/local/bin/docker-start.sh.clean && \
    mv /usr/local/bin/docker-start.sh.clean /usr/local/bin/docker-start.sh && \
    chmod +x /usr/local/bin/docker-start.sh

EXPOSE 10000

CMD ["/usr/local/bin/docker-start.sh"]

#!/bin/sh
set -e

# Ensure runtime directories exist and are writable
mkdir -p storage/framework/sessions storage/framework/views storage/framework/cache/data storage/logs bootstrap/cache database public/storage/avatars public/storage/projects public/storage/resumes
touch database/database.sqlite
chown -R www-data:www-data storage bootstrap/cache database public/storage
chmod -R 775 storage bootstrap/cache database public/storage

# Ensure a valid 32-byte base64-encoded Laravel APP_KEY
APP_KEY=$(php -r '$k = getenv("APP_KEY") ?: "malavika-portfolio-render-seed"; echo (str_starts_with($k, "base64:") && strlen((string) base64_decode(substr($k, 7), true)) === 32) ? $k : "base64:" . base64_encode(hash("sha256", $k, true));')
export APP_KEY

# Configure Apache to listen on Render's $PORT (defaults to 10000 if unset)
PORT_TO_USE="${PORT:-10000}"
sed -ri "s/Listen [0-9]+/Listen ${PORT_TO_USE}/g" /etc/apache2/ports.conf
sed -ri "s/<VirtualHost \*:[0-9]+>/<VirtualHost *:${PORT_TO_USE}>/g" /etc/apache2/sites-available/000-default.conf

# Clear stale caches
php artisan config:clear
php artisan route:clear
php artisan view:clear

# Run database migrations and idempotent seeder
php artisan migrate --force
php artisan db:seed --force

# Start Apache in foreground
exec apache2-foreground

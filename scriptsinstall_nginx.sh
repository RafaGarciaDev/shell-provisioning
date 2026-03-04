#!/bin/bash

# ============================================================
# INSTALL NGINX — Instalação e configuração do Nginx
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info()    { echo -e "${GREEN}[INFO]${NC} $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

DOMAIN="${DOMAIN:-localhost}"
APP_PORT="${APP_PORT:-3000}"
NGINX_CONF_DIR="/etc/nginx/sites-available"
NGINX_ENABLED_DIR="/etc/nginx/sites-enabled"

# ── Instalar Nginx ───────────────────────────────────────────
install_nginx() {
    log_info "Instalando Nginx..."
    apt-get update -y
    apt-get install -y nginx
    systemctl enable nginx
    systemctl start nginx
    log_info "Nginx instalado e iniciado."
}

# ── Criar virtual host ───────────────────────────────────────
configure_virtualhost() {
    log_info "Configurando virtual host para $DOMAIN..."

    cat > "$NGINX_CONF_DIR/$DOMAIN" <<EOF
server {
    listen 80;
    listen [::]:80;
    server_name $DOMAIN www.$DOMAIN;

    # Logs
    access_log /var/log/nginx/${DOMAIN}_access.log;
    error_log  /var/log/nginx/${DOMAIN}_error.log;

    # Segurança
    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-XSS-Protection "1; mode=block";
    add_header X-Content-Type-Options "nosniff";
    add_header Referrer-Policy "strict-origin-when-cross-origin";

    # Gzip
    gzip on;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml;
    gzip_min_length 1000;

    # Proxy para aplicação
    location / {
        proxy_pass         http://127.0.0.1:$APP_PORT;
        proxy_http_version 1.1;
        proxy_set_header   Upgrade \$http_upgrade;
        proxy_set_header   Connection 'upgrade';
        proxy_set_header   Host \$host;
        proxy_set_header   X-Real-IP \$remote_addr;
        proxy_set_header   X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header   X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        proxy_read_timeout 60s;
    }

    # Health check
    location /health {
        access_log off;
        return 200 "OK\n";
        add_header Content-Type text/plain;
    }

    # Arquivos estáticos
    location ~* \.(jpg|jpeg|png|gif|ico|css|js|woff2)$ {
        expires 30d;
        add_header Cache-Control "public, no-transform";
    }

    # Bloquear acesso a arquivos ocultos
    location ~ /\. {
        deny all;
        access_log off;
        log_not_found off;
    }
}
EOF

    ln -sf "$NGINX_CONF_DIR/$DOMAIN" "$NGINX_ENABLED_DIR/$DOMAIN"
    rm -f "$NGINX_ENABLED_DIR/default"
    log_info "Virtual host criado."
}

# ── Testar e recarregar Nginx ────────────────────────────────
reload_nginx() {
    log_info "Testando configuração do Nginx..."
    nginx -t
    systemctl reload nginx
    log_info "Nginx recarregado com sucesso."
}

# ── Configurar rate limiting ─────────────────────────────────
configure_rate_limit() {
    log_info "Configurando rate limiting..."

    cat > /etc/nginx/conf.d/rate_limit.conf <<EOF
limit_req_zone \$binary_remote_addr zone=api:10m rate=10r/s;
limit_req_zone \$binary_remote_addr zone=login:10m rate=5r/m;
limit_conn_zone \$binary_remote_addr zone=addr:10m;
EOF

    log_info "Rate limiting configurado."
}

main() {
    log_info "Iniciando instalação do Nginx..."
    install_nginx
    configure_rate_limit
    configure_virtualhost
    reload_nginx
    log_info "✅ Nginx configurado com sucesso para o domínio: $DOMAIN"
}

main "$@"

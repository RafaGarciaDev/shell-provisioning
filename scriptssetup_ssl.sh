#!/bin/bash

# ============================================================
# SETUP SSL — Certificado Let's Encrypt com Certbot
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info()    { echo -e "${GREEN}[INFO]${NC} $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

DOMAIN="${DOMAIN:-}"
EMAIL="${EMAIL:-}"

# ── Validações ───────────────────────────────────────────────
validate_inputs() {
    if [[ -z "$DOMAIN" ]]; then
        log_error "Variável DOMAIN não definida. Ex: DOMAIN=meusite.com ./setup_ssl.sh"
        exit 1
    fi
    if [[ -z "$EMAIL" ]]; then
        log_error "Variável EMAIL não definida. Ex: EMAIL=admin@meusite.com ./setup_ssl.sh"
        exit 1
    fi
}

# ── Instalar Certbot ─────────────────────────────────────────
install_certbot() {
    log_info "Instalando Certbot..."
    apt-get update -y
    apt-get install -y certbot python3-certbot-nginx
    log_info "Certbot instalado."
}

# ── Emitir certificado ───────────────────────────────────────
obtain_certificate() {
    log_info "Obtendo certificado SSL para $DOMAIN..."
    certbot --nginx \
        --non-interactive \
        --agree-tos \
        --email "$EMAIL" \
        --redirect \
        -d "$DOMAIN" \
        -d "www.$DOMAIN"
    log_info "Certificado emitido com sucesso."
}

# ── Configurar renovação automática ─────────────────────────
setup_auto_renew() {
    log_info "Configurando renovação automática..."

    # Certbot já instala timer systemd; verificar
    if systemctl is-active --quiet certbot.timer; then
        log_info "Timer de renovação já ativo."
    else
        # Fallback via cron
        (crontab -l 2>/dev/null; echo "0 3 * * * certbot renew --quiet --post-hook 'systemctl reload nginx'") | crontab -
        log_info "Renovação agendada via cron (diário às 03:00)."
    fi
}

# ── Hardening SSL ────────────────────────────────────────────
harden_ssl() {
    log_info "Aplicando hardening SSL..."

    cat > /etc/nginx/conf.d/ssl_hardening.conf <<'EOF'
# Protocolos e ciphers seguros
ssl_protocols TLSv1.2 TLSv1.3;
ssl_prefer_server_ciphers on;
ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384;

# Session cache
ssl_session_cache shared:SSL:10m;
ssl_session_timeout 1d;
ssl_session_tickets off;

# OCSP Stapling
ssl_stapling on;
ssl_stapling_verify on;
resolver 8.8.8.8 8.8.4.4 valid=300s;
resolver_timeout 5s;

# HSTS (180 dias)
add_header Strict-Transport-Security "max-age=15552000; includeSubDomains; preload" always;

# Headers de segurança adicionais
add_header X-Frame-Options "SAMEORIGIN" always;
add_header X-Content-Type-Options "nosniff" always;
add_header X-XSS-Protection "1; mode=block" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
add_header Permissions-Policy "camera=(), microphone=(), geolocation=()" always;
EOF

    nginx -t && systemctl reload nginx
    log_info "Hardening SSL aplicado."
}

# ── Verificar certificado ────────────────────────────────────
verify_certificate() {
    log_info "Verificando certificado..."
    certbot certificates
    log_info "Teste de renovação (dry-run)..."
    certbot renew --dry-run
    log_info "Renovação automática funcionando corretamente."
}

main() {
    log_info "Iniciando configuração SSL..."
    validate_inputs
    install_certbot
    obtain_certificate
    setup_auto_renew
    harden_ssl
    verify_certificate

    log_info "✅ SSL configurado com sucesso!"
    log_info "  Domínio:     https://$DOMAIN"
    log_info "  Certificado: /etc/letsencrypt/live/$DOMAIN/"
    log_info "  Renovação:   automática"
}

main "$@"
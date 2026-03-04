#!/bin/bash

# ============================================================
# INSTALL DB — Instalação e configuração do PostgreSQL
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info()    { echo -e "${GREEN}[INFO]${NC} $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }

DB_NAME="${DB_NAME:-appdb}"
DB_USER="${DB_USER:-appuser}"
DB_PASSWORD="${DB_PASSWORD:-$(openssl rand -base64 16)}"
DB_PORT="${DB_PORT:-5432}"
PG_VERSION="15"
BACKUP_DIR="/var/backups/postgresql"

# ── Instalar PostgreSQL ──────────────────────────────────────
install_postgresql() {
    log_info "Instalando PostgreSQL $PG_VERSION..."
    apt-get update -y
    apt-get install -y \
        postgresql-$PG_VERSION \
        postgresql-contrib-$PG_VERSION \
        postgresql-client-$PG_VERSION

    systemctl enable postgresql
    systemctl start postgresql
    log_info "PostgreSQL instalado."
}

# ── Criar banco e usuário ────────────────────────────────────
setup_database() {
    log_info "Criando banco de dados '$DB_NAME' e usuário '$DB_USER'..."

    sudo -u postgres psql <<EOF
-- Criar usuário
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = '$DB_USER') THEN
        CREATE ROLE $DB_USER LOGIN PASSWORD '$DB_PASSWORD';
    END IF;
END
\$\$;

-- Criar banco
SELECT 'CREATE DATABASE $DB_NAME OWNER $DB_USER'
WHERE NOT EXISTS (
    SELECT FROM pg_database WHERE datname = '$DB_NAME'
)\gexec

-- Permissões
GRANT ALL PRIVILEGES ON DATABASE $DB_NAME TO $DB_USER;

-- Extensões úteis
\c $DB_NAME
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";
CREATE EXTENSION IF NOT EXISTS "unaccent";
EOF

    log_info "Banco '$DB_NAME' e usuário '$DB_USER' criados."
    log_warning "Senha gerada: $DB_PASSWORD — salve em local seguro!"
}

# ── Configurar performance ───────────────────────────────────
tune_postgresql() {
    log_info "Otimizando configurações do PostgreSQL..."

    TOTAL_MEM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
    SHARED_BUFFERS=$(( TOTAL_MEM_KB / 4 / 1024 ))MB
    EFFECTIVE_CACHE=$(( TOTAL_MEM_KB * 3 / 4 / 1024 ))MB

    PG_CONF="/etc/postgresql/$PG_VERSION/main/postgresql.conf"

    cat >> "$PG_CONF" <<EOF

# ── Tuning automático ──
shared_buffers = $SHARED_BUFFERS
effective_cache_size = $EFFECTIVE_CACHE
work_mem = 16MB
maintenance_work_mem = 128MB
checkpoint_completion_target = 0.9
wal_buffers = 16MB
default_statistics_target = 100
random_page_cost = 1.1
effective_io_concurrency = 200
max_connections = 100
log_min_duration_statement = 1000
log_checkpoints = on
log_connections = on
log_lock_waits = on
EOF

    systemctl restart postgresql
    log_info "PostgreSQL otimizado."
}

# ── Configurar pg_hba.conf ───────────────────────────────────
configure_access() {
    log_info "Configurando pg_hba.conf..."

    PG_HBA="/etc/postgresql/$PG_VERSION/main/pg_hba.conf"

    cat >> "$PG_HBA" <<EOF

# App user — acesso local
host    $DB_NAME    $DB_USER    127.0.0.1/32    scram-sha-256
EOF

    systemctl reload postgresql
    log_info "Acesso configurado."
}

# ── Configurar backup automático ─────────────────────────────
setup_backup() {
    log_info "Configurando backup automático..."

    mkdir -p "$BACKUP_DIR"
    chown postgres:postgres "$BACKUP_DIR"

    cat > /usr/local/bin/pg_backup.sh <<'BACKUP'
#!/bin/bash
BACKUP_DIR="/var/backups/postgresql"
DATE=$(date +%Y%m%d_%H%M%S)
DB_NAME="${DB_NAME:-appdb}"

pg_dump -U postgres "$DB_NAME" | gzip > "$BACKUP_DIR/${DB_NAME}_${DATE}.sql.gz"

# Manter apenas os últimos 7 backups
find "$BACKUP_DIR" -name "*.sql.gz" -mtime +7 -delete

echo "[$(date)] Backup concluído: ${DB_NAME}_${DATE}.sql.gz"
BACKUP

    chmod +x /usr/local/bin/pg_backup.sh

    # Cron: backup diário às 2h
    (crontab -l 2>/dev/null; echo "0 2 * * * /usr/local/bin/pg_backup.sh >> /var/log/pg_backup.log 2>&1") | crontab -

    log_info "Backup agendado diariamente às 02:00."
}

main() {
    log_info "Iniciando instalação do PostgreSQL..."
    install_postgresql
    setup_database
    tune_postgresql
    configure_access
    setup_backup

    log_info "✅ PostgreSQL configurado com sucesso!"
    log_info "  Host:     127.0.0.1"
    log_info "  Porta:    $DB_PORT"
    log_info "  Banco:    $DB_NAME"
    log_info "  Usuário:  $DB_USER"
    log_info "  Senha:    $DB_PASSWORD"
}

main "$@"
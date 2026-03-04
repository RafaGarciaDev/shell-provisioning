#!/bin/bash

##############################################
# Script de Provisionamento Linux
# Automação completa de setup de servidor
##############################################

set -e  # Exit on error

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Funções auxiliares
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "Este script deve ser executado como root"
        exit 1
    fi
}

# Atualizar sistema
update_system() {
    log_info "Atualizando sistema..."
    apt-get update
    apt-get upgrade -y
    log_info "Sistema atualizado com sucesso"
}

# Instalar pacotes essenciais
install_essentials() {
    log_info "Instalando pacotes essenciais..."
    apt-get install -y \
        curl \
        wget \
        git \
        build-essential \
        htop \
        vim \
        tmux \
        ufw \
        fail2ban
    log_info "Pacotes essenciais instalados"
}

# Configurar firewall
setup_firewall() {
    log_info "Configurando firewall..."
    ufw --force enable
    ufw allow 22/tcp
    ufw allow 80/tcp
    ufw allow 443/tcp
    log_info "Firewall configurado"
}

# Instalar Docker
install_docker() {
    log_info "Instalando Docker..."
    curl -fsSL https://get.docker.com -o get-docker.sh
    sh get-docker.sh
    usermod -aG docker $SUDO_USER
    log_info "Docker instalado com sucesso"
}

# Instalar Docker Compose
install_docker_compose() {
    log_info "Instalando Docker Compose..."
    curl -L "https://github.com/docker/compose/releases/download/v2.20.0/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    chmod +x /usr/local/bin/docker-compose
    log_info "Docker Compose instalado"
}

# Instalar Node.js
install_nodejs() {
    log_info "Instalando Node.js..."
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
    apt-get install -y nodejs
    log_info "Node.js instalado"
}

# Instalar PostgreSQL
install_postgresql() {
    log_info "Instalando PostgreSQL..."
    apt-get install -y postgresql postgresql-contrib
    systemctl enable postgresql
    systemctl start postgresql
    log_info "PostgreSQL instalado"
}

# Instalar Nginx
install_nginx() {
    log_info "Instalando Nginx..."
    apt-get install -y nginx
    systemctl enable nginx
    systemctl start nginx
    log_info "Nginx instalado"
}

# Configurar SSH
setup_ssh() {
    log_info "Configurando SSH..."
    sed -i 's/#PermitRootLogin yes/PermitRootLogin no/' /etc/ssh/sshd_config
    sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
    systemctl restart sshd
    log_info "SSH configurado"
}

# Criar usuário
create_user() {
    log_info "Criando usuário deploy..."
    useradd -m -s /bin/bash deploy || log_warning "Usuário deploy já existe"
    usermod -aG sudo deploy
    usermod -aG docker deploy
    log_info "Usuário criado"
}

# Configurar swap
setup_swap() {
    log_info "Configurando swap..."
    fallocate -l 2G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
    log_info "Swap configurado"
}

# Instalar ferramentas de monitoramento
install_monitoring() {
    log_info "Instalando ferramentas de monitoramento..."
    apt-get install -y htop iotop nethogs
    log_info "Ferramentas instaladas"
}

# Main execution
main() {
    log_info "Iniciando provisionamento do servidor..."
    
    check_root
    update_system
    install_essentials
    setup_firewall
    create_user
    setup_swap
    install_docker
    install_docker_compose
    install_nodejs
    install_postgresql
    install_nginx
    setup_ssh
    install_monitoring
    
    log_info "✅ Provisionamento concluído com sucesso!"
    log_info "Próximos passos:"
    log_info "1. Configure as variáveis de ambiente"
    log_info "2. Deploy sua aplicação"
    log_info "3. Configure SSL com certbot"
}

main "$@"

# 🐧 Provisionamento Linux com Shell Script

Automação completa de provisionamento e configuração de servidores Linux usando Shell Script.

## ✨ Funcionalidades

- **Setup Automático**: Instalação de pacotes
- **Configuração**: Nginx, PostgreSQL, Node.js
- **Segurança**: SSL, Firewall, SSH
- **Monitoring**: Setup de agentes
- **Backup**: Estratégia automatizada
- **CI/CD**: Deploy automático

## 🛠️ Tecnologias

- **Bash**: Shell scripting
- **Ubuntu/CentOS**: SO
- **Docker**: Containerização
- **Nginx/Apache**: Web server

## 🚀 Como Usar

```bash
# Dar permissão de execução
chmod +x provision.sh

# Executar script
./provision.sh

# Com variáveis de ambiente
ENV=production ./provision.sh
```

## 📁 Estrutura

```
shell-provisioning/
├── provision.sh         # Script principal
├── scripts/
│   ├── install_nginx.sh
│   ├── install_db.sh
│   └── setup_ssl.sh
├── config/              # Arquivos de config
├── templates/           # Templates
└── README.md
```

## 💡 Funcionalidades do Script

- Validação de requisitos
- Tratamento de erros
- Logging detalhado
- Rollback automático
- Idempotência

## 📈 Use Cases

- Setup de servidor web
- Configuração de banco de dados
- Deploy de aplicação
- Backup automatizado

## 📝 Licença

MIT License

---

⭐ Se este projeto foi útil, deixe uma star!

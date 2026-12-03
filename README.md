# Enterprise IT Operations — Odoo Platform

Production-oriented workspace for deploying, operating, and maintaining **Odoo 18.0** backed by **PostgreSQL 15** via Docker Compose on Windows (Docker Desktop / WSL 2), complete with operational scripts, automated backup storage, logging, and documentation.

## Architecture Overview

```text
Enterprise-IT-Operations/
├── README.md                     # Project architecture & operational runbook
├── .env                          # Root environment variables (do not commit)
├── .gitignore                    # Git exclusion rules for secrets, logs & dumps
├── docker-compose.yml            # Root-level compose configuration (if applicable)
├── documentation/                # Architecture notes, SOPs, and runbooks
├── logs/                         # Host-level operational & script execution logs
├── reports/                      # Audit, health-check, and operational reports
├── scripts/                      # PowerShell / CLI automation & maintenance scripts
└── odoo-lab/
    ├── docker-compose.yml        # PostgreSQL 15 + Odoo 18.0 service definitions
    ├── addons/                   # Custom and third-party Odoo modules (/mnt/extra-addons)
    ├── backups/                  # Local database dumps & filestore archives
    ├── config/
    │   └── odoo.conf             # Odoo server & database connection configuration
    └── logs/                     # Odoo application & container log exports
```


### Odoo Configuration (odoo-lab/config/odoo.conf):

Verify db_host = db, db_port = 5432, db_user = odoo, and db_password match the PostgreSQL credentials.

Configure a strong admin_passwd to protect database creation, duplication, and deletion endpoints.

Include /mnt/extra-addons in addons_path when loading custom modules from odoo-lab/addons/.

Repository Hygiene (.gitignore):
Confirm .env, odoo-lab/backups/*.dump, odoo-lab/backups/*.zip, logs/, and odoo-lab/logs/ are excluded from Git commits.

#### Routine Service Management

# Stream live logs for all services
docker compose logs -f

# Stream Odoo application logs only
docker compose logs -f odoo

# Restart Odoo after updating odoo.conf or custom addons
docker compose restart odoo

# Stop services without removing containers
docker compose stop

# Stop and remove containers while preserving named volumes
docker compose down

##### Production Hardening Checklist
[ ] Replace all placeholder/development passwords (POSTGRES_PASSWORD, admin_passwd, and administrator logins) with high-entropy secrets outside Git.

[ ] Terminate TLS/HTTPS via a reverse proxy (Nginx, Caddy, or Traefik) and configure proxy_mode = True in odoo.conf.

[ ] Set list_db = False in odoo.conf on internet-facing deployments to disable public database listing and management.

[ ] Configure workers, limit_memory_soft, limit_memory_hard, and limit_time_real according to host CPU/RAM capacity.

[ ] Schedule automated backup jobs in scripts/ writing to odoo-lab/backups/ with off-site replication and periodic restore drills.

[ ] Forward container and script logs to logs/ / odoo-lab/logs/ with log rotation enabled.

#
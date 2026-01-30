#!/bin/bash
#
# Script de configuración inicial de n8n
# Uso: ./scripts/setup.sh
#

set -e

echo "=========================================="
echo "  n8n - Configuración Inicial"
echo "=========================================="

# Verificar que existe .env
if [ ! -f .env ]; then
    echo ""
    echo "Creando archivo .env desde template..."
    cp .env.example .env

    # Generar claves seguras
    ENCRYPTION_KEY=$(openssl rand -hex 32)
    JWT_SECRET=$(openssl rand -hex 32)
    POSTGRES_PASSWORD=$(openssl rand -hex 16)

    # Reemplazar en .env
    sed -i "s/genera-una-clave-segura-de-64-caracteres-aqui/$ENCRYPTION_KEY/" .env
    sed -i "s/genera-otro-secreto-seguro-de-64-caracteres/$JWT_SECRET/" .env
    sed -i "s/genera-password-seguro-para-postgres/$POSTGRES_PASSWORD/" .env

    echo "✓ Claves de seguridad generadas automáticamente"
    echo ""
    echo "IMPORTANTE: Edita .env y configura:"
    echo "  - N8N_DOMAIN (tu dominio)"
    echo "  - ACME_EMAIL (tu email para SSL)"
    echo "  - TIMEZONE (tu zona horaria)"
    echo ""
    exit 0
fi

# Verificar Docker
if ! command -v docker &> /dev/null; then
    echo "ERROR: Docker no está instalado"
    exit 1
fi

if ! command -v docker compose &> /dev/null; then
    echo "ERROR: Docker Compose no está instalado"
    exit 1
fi

echo "✓ Docker detectado"

# Cargar variables
source .env

echo "✓ Configuración cargada"
echo "  Dominio: $N8N_DOMAIN"
echo "  Timezone: $TIMEZONE"

# Crear directorios de backup
mkdir -p backups

echo ""
echo "=========================================="
echo "  Iniciando servicios..."
echo "=========================================="

docker compose pull
docker compose up -d

echo ""
echo "=========================================="
echo "  ¡n8n desplegado exitosamente!"
echo "=========================================="
echo ""
echo "Accede a: https://$N8N_DOMAIN"
echo ""
echo "Comandos útiles:"
echo "  ./scripts/n8n.sh status  - Ver estado"
echo "  ./scripts/n8n.sh logs    - Ver logs"
echo "  ./scripts/n8n.sh backup  - Crear backup"
echo ""

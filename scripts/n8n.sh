#!/bin/bash
#
# Script de gestión de n8n
# Uso: ./scripts/n8n.sh [comando]
#

set -e

# Ir al directorio del proyecto
cd "$(dirname "$0")/.."

case "$1" in
    start)
        echo "Iniciando n8n..."
        docker compose up -d
        echo "✓ n8n iniciado"
        ;;

    stop)
        echo "Deteniendo n8n..."
        docker compose down
        echo "✓ n8n detenido"
        ;;

    restart)
        echo "Reiniciando n8n..."
        docker compose restart
        echo "✓ n8n reiniciado"
        ;;

    logs)
        SERVICE=${2:-n8n}
        docker compose logs -f $SERVICE
        ;;

    status)
        echo "Estado de los servicios:"
        echo ""
        docker compose ps
        echo ""

        # Verificar salud
        echo "Health checks:"
        if docker compose exec -T postgres pg_isready -U n8n &>/dev/null; then
            echo "  ✓ PostgreSQL: OK"
        else
            echo "  ✗ PostgreSQL: ERROR"
        fi

        if docker compose exec -T redis redis-cli ping &>/dev/null; then
            echo "  ✓ Redis: OK"
        else
            echo "  ✗ Redis: ERROR"
        fi

        # Queue stats
        echo ""
        echo "Cola de jobs:"
        WAITING=$(docker compose exec -T redis redis-cli LLEN bull:n8n:waiting 2>/dev/null || echo "0")
        ACTIVE=$(docker compose exec -T redis redis-cli LLEN bull:n8n:active 2>/dev/null || echo "0")
        FAILED=$(docker compose exec -T redis redis-cli LLEN bull:n8n:failed 2>/dev/null || echo "0")
        echo "  En espera: $WAITING"
        echo "  Activos: $ACTIVE"
        echo "  Fallidos: $FAILED"
        ;;

    update)
        echo "Actualizando n8n a la última versión..."
        docker compose pull
        docker compose up -d
        echo "✓ n8n actualizado"
        ;;

    backup)
        BACKUP_DIR="backups/$(date +%Y%m%d_%H%M%S)"
        mkdir -p "$BACKUP_DIR"

        echo "Creando backup en $BACKUP_DIR..."

        # Exportar workflows
        echo "  Exportando workflows..."
        docker compose exec -T n8n n8n export:workflow --all --output=/tmp/workflows.json 2>/dev/null || true
        docker cp n8n_main:/tmp/workflows.json "$BACKUP_DIR/" 2>/dev/null || true

        # Exportar credenciales
        echo "  Exportando credenciales..."
        docker compose exec -T n8n n8n export:credentials --all --output=/tmp/credentials.json 2>/dev/null || true
        docker cp n8n_main:/tmp/credentials.json "$BACKUP_DIR/" 2>/dev/null || true

        # Backup PostgreSQL
        echo "  Backup de PostgreSQL..."
        docker compose exec -T postgres pg_dump -U n8n n8n > "$BACKUP_DIR/postgres.sql" 2>/dev/null || true

        # Comprimir
        tar -czf "${BACKUP_DIR}.tar.gz" -C "$(dirname $BACKUP_DIR)" "$(basename $BACKUP_DIR)"
        rm -rf "$BACKUP_DIR"

        echo "✓ Backup completado: ${BACKUP_DIR}.tar.gz"
        ;;

    restore)
        if [ -z "$2" ]; then
            echo "Uso: $0 restore <archivo_backup.tar.gz>"
            exit 1
        fi

        BACKUP_FILE=$2
        RESTORE_DIR="/tmp/n8n_restore_$$"

        echo "Restaurando desde $BACKUP_FILE..."

        mkdir -p "$RESTORE_DIR"
        tar -xzf "$BACKUP_FILE" -C "$RESTORE_DIR"
        BACKUP_DIR=$(find "$RESTORE_DIR" -maxdepth 1 -type d | tail -1)

        # Restaurar PostgreSQL
        if [ -f "$BACKUP_DIR/postgres.sql" ]; then
            echo "  Restaurando PostgreSQL..."
            docker compose exec -T postgres psql -U n8n n8n < "$BACKUP_DIR/postgres.sql"
        fi

        # Importar workflows
        if [ -f "$BACKUP_DIR/workflows.json" ]; then
            echo "  Importando workflows..."
            docker cp "$BACKUP_DIR/workflows.json" n8n_main:/tmp/
            docker compose exec -T n8n n8n import:workflow --input=/tmp/workflows.json
        fi

        rm -rf "$RESTORE_DIR"

        echo "✓ Restauración completada"
        echo "  Reinicia n8n: $0 restart"
        ;;

    shell)
        docker compose exec n8n sh
        ;;

    scale-workers)
        COUNT=${2:-2}
        echo "Escalando a $COUNT workers..."
        docker compose up -d --scale n8n-worker=$COUNT
        echo "✓ Workers escalados a $COUNT"
        ;;

    *)
        echo "Uso: $0 {start|stop|restart|logs|status|update|backup|restore|shell|scale-workers}"
        echo ""
        echo "Comandos:"
        echo "  start          - Iniciar todos los servicios"
        echo "  stop           - Detener todos los servicios"
        echo "  restart        - Reiniciar servicios"
        echo "  logs [service] - Ver logs (default: n8n)"
        echo "  status         - Ver estado y health checks"
        echo "  update         - Actualizar a última versión"
        echo "  backup         - Crear backup completo"
        echo "  restore <file> - Restaurar desde backup"
        echo "  shell          - Abrir shell en contenedor n8n"
        echo "  scale-workers  - Escalar número de workers"
        exit 1
        ;;
esac

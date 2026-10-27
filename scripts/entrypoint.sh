#!/bin/bash
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if we're running migrations
if [ "$1" = "migrate" ]; then
    log_info "Starting Paperclip migrations..."
    
    # Wait for PostgreSQL to be ready
    log_info "Waiting for PostgreSQL at ${DB_HOST}:${DB_PORT}..."
    MAX_ATTEMPTS=30
    ATTEMPT=0
    
    until psql -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d "${DB_NAME}" -c "SELECT 1" > /dev/null 2>&1; do
        ATTEMPT=$((ATTEMPT + 1))
        if [ $ATTEMPT -ge $MAX_ATTEMPTS ]; then
            log_error "PostgreSQL failed to become ready after $MAX_ATTEMPTS attempts"
            exit 1
        fi
        log_warn "PostgreSQL not ready yet (attempt $ATTEMPT/$MAX_ATTEMPTS), retrying in 2s..."
        sleep 2
    done
    
    log_info "PostgreSQL is ready!"
    
    # Run Drizzle migrations
    # Adjust command based on Paperclip's actual migration setup
    log_info "Running Drizzle migrations..."
    if pnpm --filter @paperclipai/db exec tsx src/migrate.ts; then
        log_info "Migrations completed successfully!"
        exit 0
    else
        log_error "Migrations failed!"
        exit 1
    fi
else
    # Default: run dev server
    log_info "Starting Paperclip dev server on port 8080..."
    exec pnpm dev
fi

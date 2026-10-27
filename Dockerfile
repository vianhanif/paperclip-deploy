# Multi-stage: builder + runtime
FROM node:24-trixie-slim AS builder

WORKDIR /build

# Install pnpm
RUN npm install -g pnpm

# Copy upstream paperclip source (assumes git submodule or pre-cloned)
# For now, copy from working directory
COPY --chown=node:node . .

# Install dependencies (frozen lockfile for reproducibility)
RUN pnpm install --frozen-lockfile

# Build (if needed; Paperclip may have build step)
RUN pnpm run build || true

# Runtime stage
FROM node:24-trixie-slim

WORKDIR /app

# Create non-root user
RUN groupadd -r appuser && useradd -r -g appuser appuser

# Install psql for migration readiness checks
RUN apt-get update && apt-get install -y postgresql-client && rm -rf /var/lib/apt/lists/*

# Copy from builder
COPY --from=builder --chown=appuser:appuser /build /app

# Install pnpm
RUN npm install -g pnpm

# Copy entrypoint script
COPY --chown=appuser:appuser scripts/entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh

# Switch to non-root
USER appuser

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD node -e "require('http').get('http://localhost:8080/api/health', (r) => process.exit(r.statusCode === 200 ? 0 : 1))" || exit 1

EXPOSE 8080

# Default: run dev server (override with /entrypoint.sh migrate for initContainer)
CMD ["pnpm", "dev"]

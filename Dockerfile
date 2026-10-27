# Minimal self-hosted Paperclip build
# Uses upstream Paperclip's pnpm + Node for dev/testing purposes
FROM node:24-trixie-slim AS base

RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl postgresql-client \
  && rm -rf /var/lib/apt/lists/* \
  && corepack enable

WORKDIR /app

# Copy root package manifests + patches (needed for pnpm to resolve correctly)
COPY src/paperclip/package.json src/paperclip/pnpm-workspace.yaml src/paperclip/pnpm-lock.yaml ./
COPY src/paperclip/.npmrc ./
COPY src/paperclip/patches/ ./patches/

# Copy all package.json files from workspace (pnpm resolution needs them)
COPY src/paperclip/cli/package.json cli/
COPY src/paperclip/server/package.json server/
COPY src/paperclip/ui/package.json ui/
COPY src/paperclip/packages/ packages/
COPY src/paperclip/scripts/link-plugin-dev-sdk.mjs scripts/

# Install dependencies
# First: resolve any manifest drift (similar to upstream CI)
# Then: install from frozen lock with exact pinned versions
RUN pnpm install --resolution-only --ignore-scripts --no-frozen-lockfile \
  && pnpm install --frozen-lockfile

# Copy full source
COPY src/paperclip/ ./

# Build server (UI optional for server-only dev)
ENV NODE_OPTIONS=--max-old-space-size=2048
RUN pnpm --filter @paperclipai/server build || true

# Runtime stage
FROM node:24-trixie-slim

RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates postgresql-client tini \
  && rm -rf /var/lib/apt/lists/* \
  && corepack enable

RUN useradd -m -u 1000 appuser

WORKDIR /app

# Copy built app from builder
COPY --from=base --chown=appuser:appuser /app /app

# Copy entrypoint
COPY scripts/entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh

USER appuser

EXPOSE 3100

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3100/api/health', (r) => process.exit(r.statusCode === 200 ? 0 : 1))" || exit 1

ENTRYPOINT ["/usr/bin/tini", "-s", "--"]
CMD ["pnpm", "dev"]

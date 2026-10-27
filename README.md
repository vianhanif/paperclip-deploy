# Paperclip Deploy

Self-hosted Paperclip on k3d (Kubernetes) with embedded PostgreSQL. Local development stack, containerized and portable.

## Prerequisites

- **Colima** (or Docker Desktop): `brew install colima && colima start --cpu 4 --memory 4 --kubernetes`
- **kubectl**: `brew install kubectl`
- **kustomize**: `brew install kustomize`
- **make**
- **git**

## Quick Start

```bash
# 1. Clone this repo and set up environment
git clone https://github.com/YOUR_USERNAME/paperclip-deploy.git
cd paperclip-deploy

# 2. Copy and configure secrets
cp base/secret.example.yaml base/secret.yaml
# Edit base/secret.yaml with your own values (or use defaults for dev)

# 3. Build and deploy
make build
make up

# 4. Port-forward Paperclip
kubectl -n paperclip port-forward svc/paperclip 18080:8080 &

# 5. Access
open http://localhost:18080
# Health check: curl http://localhost:18080/api/health
```

## Project Structure

```
paperclip-deploy/
├── Dockerfile          # Multi-stage Node 24 build
├── Makefile            # Orchestration targets
├── .env.example        # Environment template
├── base/               # Kustomize base manifests
│   ├── namespace.yaml
│   ├── deployment.yaml (Paperclip + initContainer)
│   ├── service.yaml
│   ├── configmap.yaml
│   ├── secret.example.yaml
│   ├── postgres/       # PostgreSQL StatefulSet
│   │   ├── statefulset.yaml
│   │   ├── service.yaml (headless)
│   │   └── pvc.yaml
│   └── kustomization.yaml
├── overlays/
│   └── local/          # Local k3d patches
│       ├── kustomization.yaml
│       └── nodeport-patch.yaml
└── scripts/
    └── entrypoint.sh   # Migration runner for initContainer
```

## Architecture

- **Paperclip Server**: Deployment (1 replica), Node 24 runtime, 8080 internal
- **PostgreSQL 16**: StatefulSet (1 replica), 5432 internal, 1 Gi PVC (local-path)
- **Migrations**: Drizzle ORM via initContainer before main container starts
- **Networking**: Paperclip exposed on NodePort 18080, Postgres on ClusterIP only
- **Namespace**: `paperclip` (isolated)

## Make Targets

```bash
make build      # Build docker image: paperclip:local
make up         # Deploy to k3d: kustomize build overlays/local | kubectl apply -f -
make down       # Remove all resources
make logs       # Follow Paperclip deployment logs
make shell      # Exec into running Paperclip pod (bash)
make reset      # Full cleanup: delete namespace, PVCs, secrets
make validate   # Run kustomize build validation only
```

## Troubleshooting

### InitContainer stuck or failing
```bash
kubectl -n paperclip describe pod deployment/paperclip-<hash>
kubectl -n paperclip logs <pod-name> -c postgres-migrate
```

### Postgres connection refused
```bash
# Check if Postgres StatefulSet is running
kubectl -n paperclip get statefulset postgres
kubectl -n paperclip logs statefulset/postgres

# Verify service discovery
kubectl -n paperclip run -it --rm debug --image=postgres:16-alpine --restart=Never -- \
  psql -h postgres-0.postgres.paperclip.svc.cluster.local -U paperclip -d paperclip -c "SELECT 1"
```

### Port-forward not working
```bash
# Ensure svc/paperclip is running
kubectl -n paperclip get svc
# Re-establish port-forward
pkill -f "port-forward svc/paperclip"
kubectl -n paperclip port-forward svc/paperclip 18080:8080
```

## Configuration

### Environment Variables (configmap.yaml)
- `NODE_ENV`: `development` (changeable via overlay)
- `LOG_LEVEL`: `info`
- `DB_HOST`: `postgres-0.postgres.paperclip.svc.cluster.local` (Kubernetes headless service DNS)
- `DB_PORT`: `5432`
- `DB_NAME`: `paperclip`

### Secrets (base/secret.yaml)
Create from `secret.example.yaml` and set:
- `DB_USER`: PostgreSQL username
- `DB_PASSWORD`: PostgreSQL password
- Any API keys or credentials needed by Paperclip

**Note:** `secret.yaml` is `.gitignore`d. Never commit real secrets.

## Development Workflow

```bash
# 1. Make code changes locally (in cloned paperclip source)
# 2. Rebuild and redeploy
make build
make down
make up

# 3. Tail logs
make logs

# 4. Debug in container
make shell
```

## Roadmap

- [ ] Add Ingress for HTTPS (local self-signed cert)
- [ ] Prometheus + Grafana sidecars for monitoring
- [ ] Multi-node Postgres replica (StatefulSet scale)
- [ ] CI/CD pipeline (GitHub Actions: build → test → push to GHCR)
- [ ] Production overlay (resource limits, HPA, external DB)

## License

MIT. See LICENSE file.

## Contributing

Fork, branch, PR. Keep manifests DRY and kustomize-friendly.

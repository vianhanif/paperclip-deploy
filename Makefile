.PHONY: build up down logs shell reset validate

IMAGE_NAME := paperclip:local
NAMESPACE := paperclip

build:
	@echo "Building Docker image: $(IMAGE_NAME)"
	docker build -f src/paperclip/Dockerfile --target production -t $(IMAGE_NAME) src/paperclip/
	@echo "Build complete. Image: $(IMAGE_NAME)"

up:
	@echo "Deploying to k3d..."
	kustomize build overlays/local | kubectl apply -f -
	@echo "Waiting for Paperclip deployment..."
	kubectl -n $(NAMESPACE) rollout status deployment/paperclip --timeout=5m
	@echo "✓ Deployment ready"
	@echo "Port-forward: kubectl -n $(NAMESPACE) port-forward svc/paperclip 18080:8080"

down:
	@echo "Removing deployment..."
	kustomize build overlays/local | kubectl delete -f -
	@echo "✓ Removed"

logs:
	kubectl -n $(NAMESPACE) logs -f deployment/paperclip --all-containers=true

shell:
	@POD=$$(kubectl -n $(NAMESPACE) get pod -l app=paperclip -o jsonpath='{.items[0].metadata.name}'); \
	if [ -z "$$POD" ]; then echo "No Paperclip pod found"; exit 1; fi; \
	kubectl -n $(NAMESPACE) exec -it $$POD -- /bin/bash

reset:
	@echo "Full reset: deleting namespace (removes all resources + PVCs + secrets)..."
	kubectl delete namespace $(NAMESPACE) --ignore-not-found
	@echo "✓ Reset complete"

validate:
	@echo "Validating kustomize build..."
	kustomize build overlays/local > /tmp/paperclip-manifest.yaml
	@echo "✓ Valid. Output saved to /tmp/paperclip-manifest.yaml"
	@kubectl apply -f /tmp/paperclip-manifest.yaml --dry-run=client
	@echo "✓ Kubectl dry-run passed"

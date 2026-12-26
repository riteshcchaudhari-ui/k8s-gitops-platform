#!/usr/bin/env bash
# Usage: bash scripts/bootstrap.sh kind|eks
set -euo pipefail
MODE=${1:-}
[[ "$MODE" == kind || "$MODE" == eks ]] || { echo "Usage: $0 kind|eks"; exit 1; }
: "${NEXTAUTH_SECRET:?export karo}" "${JWT_SECRET:?export karo}"
: "${GRAFANA_PASSWORD:?export karo}" "${SLACK_WEBHOOK_URL:?export karo}"

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT/../k8s-gitops-config"

if [ "$MODE" = kind ] && ! kind get clusters | grep -qx capstone; then
  kind create cluster --config "$ROOT/kind/kind-config.yaml"
fi
CTX=$(kubectl config current-context)
read -r -p "Cluster '$CTX' par install karna hai? (yes/no) " ok; [ "$ok" = yes ] || exit 1

secret() { local ns=$1 name=$2; shift 2
  kubectl -n "$ns" create secret generic "$name" "$@" --dry-run=client -o yaml | kubectl apply -f -; }

kubectl apply -f platform/namespaces.yaml
kubectl create ns argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f platform/rbac/
for ns in staging production; do
  secret $ns easyshop-secrets --from-literal=NEXTAUTH_SECRET="$NEXTAUTH_SECRET" --from-literal=JWT_SECRET="$JWT_SECRET"
done
secret monitoring grafana-admin --from-literal=admin-user=admin --from-literal=admin-password="$GRAFANA_PASSWORD"
secret monitoring alertmanager-slack --from-literal=url="$SLACK_WEBHOOK_URL"

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add traefik https://traefik.github.io/charts
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

MON=(-f platform/monitoring-values.yaml)
TRF=(-f platform/traefik-values.yaml)
MS=(-f platform/metrics-server-values.yaml)
if [ "$MODE" = eks ]; then
  MON+=(-f "$ROOT/terraform/eks-values/monitoring.yaml")
  GEN="$ROOT/../k8s-ansible-config/generated/scrape-values.yaml"
  if [ -f "$GEN" ]; then MON+=(-f "$GEN"); else echo "NOTE: run script again"; fi
  TRF=(-f "$ROOT/terraform/eks-values/traefik.yaml")
  MS=()
  kubectl apply -f - <<EOF
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: gp3
  annotations: {storageclass.kubernetes.io/is-default-class: "true"}
provisioner: ebs.csi.aws.com
parameters: {type: gp3, encrypted: "true"}
volumeBindingMode: WaitForFirstConsumer
EOF
fi

helm upgrade --install monitoring prometheus-community/kube-prometheus-stack -n monitoring --version 92.10.1 "${MON[@]}"
helm upgrade --install traefik traefik/traefik -n traefik --create-namespace --version 39.0.9 "${TRF[@]}"
helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system --version 3.14.0 ${MS[@]+"${MS[@]}"}
helm upgrade --install argocd argo/argo-cd -n argocd --version 10.10.5 -f platform/argocd-values.yaml --wait
kubectl apply -f platform/argocd-ingress.yaml
kubectl apply -R -f apps/
echo "Done. Seed apps manual is synced : press sync from ArgoCD UI (old data get deleted)."

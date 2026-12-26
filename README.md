# k8s-gitops-platform (Capstone 5)
EasyShop (Next.js + MongoDB) on Kubernetes with Terraform, Ansible, Helm, ArgoCD, Prometheus and Grafana.

Repos: this one (app, Terraform, scripts, docs), [k8s-gitops-config](https://github.com/riteshcchaudhari-ui/k8s-gitops-config)
(charts, ArgoCD apps, monitoring), [k8s-ansible-config](https://github.com/riteshcchaudhari-ui/k8s-ansible-config) (node configuration).

## Architecture
```mermaid
flowchart LR
  U[User] --> T[Traefik] --> W[easyshop-web + HPA] --> M[(MongoDB)]
  P[Prometheus] --> G[Grafana]
  P --> AM[Alertmanager] --> S[Slack]
  A[Ansible] -- SSH --> N[Node Exporter on EC2]
  P --> N
```

## GitOps flow
```mermaid
flowchart LR
  D[Developer] -->|PR| C[gitops-config main]
  AR[ArgoCD] -->|watches| C
  AR -->|sync + self-heal| K[Cluster]
  CI[GitHub Actions] -->|image push| H[Docker Hub] --> K
```

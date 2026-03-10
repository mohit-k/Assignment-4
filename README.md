# AI-Native DevOps Assignment 4: Secure API Platform using Kong on Kubernetes

## Tech Stack

| Component       | Choice                                  |
|-----------------|-----------------------------------------|
| Microservice    | Python 3.12 + FastAPI                   |
| Database        | SQLite (file-based, auto-init on start) |
| Password Hash   | bcrypt                                  |
| JWT             | HS256 via PyJWT, secret from env var    |
| API Gateway     | Kong OSS 3.6, DB-less declarative mode  |
| WAF / DDoS      | NGINX + ModSecurity (OWASP CRS)         |
| Orchestration   | Kubernetes (kind)                       |
| Packaging       | Helm 3 charts                           |
| IaC             | Terraform (Kubernetes + Helm providers) |

---

## Architecture Overview

```
                    ┌───────────────────────────────┐
                    │         Client (curl)          │
                    └──────────────┬────────────────┘
                                   │
                    ┌──────────────▼────────────────┐
                    │   WAF / DDoS Protection        │
                    │  (NGINX + ModSecurity OWASP)   │
                    │   Service: kong-waf:80          │
                    └──────────────┬────────────────┘
                                   │
                    ┌──────────────▼────────────────┐
                    │       Kong API Gateway          │
                    │  (DB-less declarative mode)     │
                    │  Plugins:                       │
                    │   • JWT (on /users only)        │
                    │   • Rate Limiting (10 req/min)  │
                    │   • IP Restriction (allowlist)  │
                    │   • Pre-function (custom Lua)   │
                    │   Service: kong-proxy:8000      │
                    └──────────────┬────────────────┘
                                   │
                    ┌──────────────▼────────────────┐
                    │       User Service (FastAPI)    │
                    │  Endpoints:                     │
                    │   POST /login     (public)      │
                    │   GET  /verify    (public)      │
                    │   GET  /users     (JWT via Kong)│
                    │   GET  /health    (public)      │
                    │   Service: user-service:80      │
                    └───────────────────────────────┘
```

---

## Repository Structure

```
Assignment-4/
├── .gitignore
├── README.md
├── ai-usage.md
├── microservice/
│   ├── Dockerfile
│   └── app/
│       ├── __init__.py
│       ├── main.py              # FastAPI application
│       ├── auth.py              # JWT create/verify helpers
│       ├── database.py          # SQLite init + access
│       └── requirements.txt
├── helm/
│   ├── user-service/
│   │   ├── Chart.yaml
│   │   ├── values.yaml
│   │   └── templates/
│   │       ├── _helpers.tpl
│   │       ├── deployment.yaml
│   │       ├── service.yaml
│   │       ├── secret.yaml
│   │       └── pvc.yaml
│   └── kong/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│           ├── _helpers.tpl
│           ├── configmap-kong.yaml
│           ├── configmap-lua.yaml
│           ├── deployment.yaml
│           ├── service.yaml
│           ├── secret.yaml
│           ├── waf-configmap.yaml
│           ├── waf-deployment.yaml
│           └── waf-service.yaml
├── kong/
│   ├── kong.yaml
│   └── plugins/
│       └── custom.lua
├── k8s/
│   └── deployment.yaml
└── terraform/
    ├── versions.tf
    ├── providers.tf
    ├── variables.tf
    ├── main.tf
    ├── outputs.tf
    └── terraform.tfvars.example
```

---

## API Request Flow

### JWT Authentication Flow

1. Client calls `POST /login` with credentials → passes through WAF → Kong (public route) → user-service validates and returns JWT.
2. Client calls `GET /users` with `Authorization: Bearer <token>` → passes through WAF → Kong validates JWT via JWT plugin → if valid, proxies to user-service → returns user list.
3. Client calls `GET /verify` with `Authorization: Bearer <token>` → passes through WAF → Kong (public route, no JWT check) → user-service verifies token and returns payload.

### Auth Bypass Strategy

Routes `/health`, `/login`, and `/verify` are **public** — the Kong JWT plugin is scoped **only** to the `users-route`. All other routes pass through without JWT validation at the gateway level.

---

## Deploy with Helm (Manual)

### Prerequisites

- Docker
- kind (`brew install kind`)
- kubectl
- Helm 3 (`brew install helm`)

### Step 1: Create kind cluster

```bash
kind create cluster --name kong-assignment4
```

### Step 2: Build and load microservice image

```bash
cd microservice
docker build -t user-service:latest .
kind load docker-image user-service:latest --name kong-assignment4
cd ..
```

### Step 3: Deploy user-service

```bash
helm upgrade --install user-service ./helm/user-service \
  --set env.jwtSecret="my-super-secret-key-123" \
  --set image.repository=user-service \
  --set image.tag=latest \
  --set image.pullPolicy=Never
```

### Step 4: Deploy Kong + WAF

```bash
helm upgrade --install kong ./helm/kong \
  --set jwt.secret="my-super-secret-key-123" \
  --set userService.host=user-service \
  --set userService.port=80
```

### Step 5: Verify pods are running

```bash
kubectl get pods
# Expected: user-service, kong, kong-waf all Running 1/1
```

### Step 6: Port-forward

```bash
kubectl port-forward svc/kong-waf 8080:80 &
```

---

## Deploy with Terraform

### Prerequisites

- All of the above plus Terraform >= 1.3

### Step 1: Create kind cluster and load image (outside Terraform)

```bash
kind create cluster --name kong-assignment4
cd microservice && docker build -t user-service:latest . && cd ..
kind load docker-image user-service:latest --name kong-assignment4
```

> **Note**: The kind cluster and Docker image build are managed outside Terraform. Terraform handles namespace creation and Helm release management.

### Step 2: Configure Terraform

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your desired values (especially jwt_secret)
```

### Step 3: Deploy

```bash
terraform init
terraform plan
terraform apply
```

### Step 4: Access

```bash
kubectl port-forward svc/kong-waf 8080:80 &
curl http://localhost:8080/health
```

### Terraform Variables

| Variable            | Description                      | Default                  |
|---------------------|----------------------------------|--------------------------|
| `jwt_secret`        | JWT signing secret (sensitive)   | *required*               |
| `kubeconfig_context`| Kubectl context                  | `kind-kong-assignment4`  |
| `allowed_cidrs`     | IP allowlist                     | `["0.0.0.0/0"]`         |
| `rate_limit_per_minute` | Rate limit per IP           | `10`                     |
| `waf_enabled`       | Enable ModSecurity WAF           | `true`                   |

---

## Testing

### Health Check (public)

```bash
curl -s http://localhost:8080/health
# {"status":"ok"}
```

### Custom Lua Header Injection

```bash
curl -sI http://localhost:8080/health | grep X-Platform
# X-Platform: kong-secure-api
```

### Login and get JWT

```bash
TOKEN=$(curl -s -X POST http://localhost:8080/login \
  -H "Content-Type: application/json" \
  -d '{"username":"demo","password":"demo123"}' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])")
echo $TOKEN
```

### Verify Token (public — no JWT required at Kong)

```bash
curl -s http://localhost:8080/verify -H "Authorization: Bearer $TOKEN"
# {"valid":true,"payload":{...}}
```

### List Users (protected — JWT required by Kong)

```bash
# Without token — blocked by Kong
curl -s http://localhost:8080/users
# {"message":"Unauthorized"}

# With token — success
curl -s http://localhost:8080/users -H "Authorization: Bearer $TOKEN"
# {"users":[{"id":1,"username":"demo","created_at":"..."}]}
```

### Rate Limiting (429 after 10 req/min)

```bash
for i in $(seq 1 12); do
  echo "Request $i: $(curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/health)"
done
# First 10: 200, then 429
```

### IP Whitelisting

```bash
# Restrict to only 10.0.0.0/8 (blocks local traffic)
helm upgrade kong ./helm/kong \
  --set "allowedCIDRs[0]=10.0.0.0/8" \
  --set jwt.secret="my-super-secret-key-123"

# Wait for rollout, then:
curl -s http://localhost:8080/health
# {"message":"Your IP address is not allowed"} (403)

# Restore access:
helm upgrade kong ./helm/kong \
  --set "allowedCIDRs[0]=0.0.0.0/0" \
  --set jwt.secret="my-super-secret-key-123"
```

### WAF/DDoS Protection (ModSecurity OWASP CRS)

```bash
# SQL injection — blocked
curl -s -o /dev/null -w "%{http_code}" "http://localhost:8080/health?id=1%20OR%201%3D1"
# 403

# XSS payload — blocked
curl -s -o /dev/null -w "%{http_code}" "http://localhost:8080/health?q=%3Cscript%3Ealert(1)%3C/script%3E"
# 403

# Normal request — allowed
curl -s http://localhost:8080/health
# {"status":"ok"} (200)
```

---

## DDoS / WAF Protection

### Why NGINX + ModSecurity (OWASP CRS)?

- **Open-source and self-managed** — no vendor lock-in
- **OWASP CRS** — industry-standard rules for SQLi, XSS, RCE, LFI, etc.
- **Drop-in reverse proxy** — sits transparently in front of Kong
- **Battle-tested** — ModSecurity is the most widely deployed WAF engine

### Integration

Traffic path: `Client → NGINX (ModSecurity + OWASP CRS) → Kong Proxy → user-service`

The WAF is deployed as a separate Deployment within the Kong Helm chart, with its own Service. The `BACKEND` env var configures the OWASP CRS image to proxy all traffic to `kong-proxy:8000`.

---

## Troubleshooting

### Kong OOMKilled
Kong 3.6 requires ~512MB–1GB RAM. The chart defaults to 1Gi limit. If you see OOMKilled, increase `resources.limits.memory` in `helm/kong/values.yaml`.

### WAF port error
The `owasp/modsecurity-crs:nginx-alpine` image now runs as non-root and requires ports > 1024. The chart is configured to use port 8080 internally.

### Rate limit counter not resetting
Rate limiting is per-minute. Wait 60 seconds for the counter to reset.

### PVC stuck in Pending
If using kind, the default StorageClass should work. If not, set `persistence.enabled=false` to use `emptyDir`.

### Docker not running
kind requires Docker. Start Docker Desktop before creating the cluster.

---

## Configuration Reference

### user-service Helm values

| Key                     | Default                          | Description                    |
|-------------------------|----------------------------------|--------------------------------|
| `image.repository`      | `user-service`                  | Docker image name              |
| `image.tag`             | `latest`                        | Docker image tag               |
| `image.pullPolicy`      | `IfNotPresent`                  | Image pull policy              |
| `env.jwtSecret`         | `super-secret-jwt-key-change-me`| JWT signing secret             |
| `env.jwtExpirySeconds`  | `1800`                          | Token expiry (seconds)         |
| `persistence.enabled`   | `true`                          | Use PVC for SQLite             |
| `persistence.size`      | `256Mi`                         | PVC size                       |

### Kong Helm values

| Key                | Default                          | Description                        |
|--------------------|----------------------------------|------------------------------------|
| `jwt.secret`       | `super-secret-jwt-key-change-me` | JWT secret (must match user-svc)   |
| `rateLimit.minute`  | `10`                            | Rate limit requests per minute     |
| `allowedCIDRs`     | `["0.0.0.0/0"]`                 | IP allowlist CIDRs                 |
| `customLua`        | *(header injection)*             | Lua code for pre-function plugin   |
| `waf.enabled`      | `true`                          | Deploy ModSecurity WAF layer       |

---

## Cleanup

```bash
helm uninstall kong
helm uninstall user-service
kind delete cluster --name kong-assignment4

# If using Terraform:
cd terraform && terraform destroy -var 'jwt_secret=my-super-secret-key-123'
```

---

## Demo Script (~5 minutes)

### Screen 1: Show Architecture (30s)
- Open this README, show the architecture diagram
- "Client → WAF (ModSecurity OWASP CRS) → Kong Gateway → User Service"

### Screen 2: Cluster & Pods (30s)
```bash
kubectl get pods
# Show: user-service, kong, kong-waf — all Running 1/1
kubectl get svc
# Show: user-service (ClusterIP), kong-proxy (ClusterIP), kong-waf (NodePort)
```

### Screen 3: Health Check + Custom Lua Header (30s)
```bash
curl -s http://localhost:8080/health
# {"status":"ok"}

curl -sI http://localhost:8080/health | grep X-Platform
# X-Platform: kong-secure-api
```
**Say**: "Custom Lua pre-function plugin injects X-Platform header on every response."

### Screen 4: JWT Flow — Login, Verify, Protected Route (1m)
```bash
# Login
TOKEN=$(curl -s -X POST http://localhost:8080/login \
  -H "Content-Type: application/json" \
  -d '{"username":"demo","password":"demo123"}' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])")
echo $TOKEN

# Verify (public — no JWT check at Kong)
curl -s http://localhost:8080/verify -H "Authorization: Bearer $TOKEN"
# {"valid":true,"payload":{...}}

# Protected /users WITHOUT token
curl -s http://localhost:8080/users
# {"message":"Unauthorized"}

# Protected /users WITH token
curl -s http://localhost:8080/users -H "Authorization: Bearer $TOKEN"
# {"users":[{"id":1,"username":"demo","created_at":"..."}]}
```
**Say**: "JWT plugin scoped only to /users. /health, /login, /verify bypass JWT — auth bypass strategy."

### Screen 5: Rate Limiting (30s)
```bash
for i in $(seq 1 12); do
  echo "Request $i: $(curl -s -o /dev/null -w '%{http_code}' http://localhost:8080/health)"
done
# First 10: 200, then 429 — rate limited
```
**Say**: "Kong rate-limiting: 10 req/min per IP. Requests 11+ get HTTP 429."

### Screen 6: WAF / DDoS Protection (45s)
```bash
# SQL injection — blocked
curl -s -o /dev/null -w "HTTP %{http_code}" "http://localhost:8080/health?id=1%20OR%201%3D1"
# HTTP 403

# XSS — blocked
curl -s -o /dev/null -w "HTTP %{http_code}" "http://localhost:8080/health?q=%3Cscript%3Ealert(1)%3C/script%3E"
# HTTP 403

# Normal — passes
curl -s http://localhost:8080/health
# {"status":"ok"}
```
**Say**: "ModSecurity with OWASP CRS. Open-source WAF. Blocks SQLi/XSS at the gateway before traffic reaches Kong."

### Screen 7: IP Whitelisting (30s)
```bash
helm upgrade kong ./helm/kong \
  --set "allowedCIDRs[0]=10.0.0.0/8" \
  --set jwt.secret="my-super-secret-key-123"
# After pod restarts:
curl -s http://localhost:8080/health
# 403 — IP blocked
```
**Say**: "Kong ip-restriction with configurable CIDR allowlist."

### Screen 8: Terraform (30s)
```bash
cd terraform && cat main.tf | head -20
terraform plan -var 'jwt_secret=my-super-secret-key-123'
# 2 resources: helm_release.user_service, helm_release.kong
```
**Say**: "Full IaC: Terraform manages Helm releases with parameterized variables and externalized secrets."

### Screen 9: Wrap-up (15s)
**Say**: "Complete secure API platform: FastAPI microservice, Kong with JWT + rate limiting + IP restriction, custom Lua plugin, ModSecurity WAF, deployed via Helm and Terraform."

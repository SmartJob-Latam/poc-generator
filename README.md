# poc-generator

GitHub Actions pipeline que genera aplicaciones web POC usando Claude Code CLI y las publica en GitHub Pages. Es el agente **POC Generator** del pipeline SmartForge.

Reemplaza el Cloud Run Job `claude-code-job` eliminando la necesidad de mantener una imagen Docker, un Service Account con SA key, y un Job de Cloud Run.

---

## Cómo funciona

```
N8N (etapa POC Generator del pipeline SmartForge)
  │
  └─► POST /repos/SmartJob-Latam/poc-generator/actions/workflows/generate.yml/dispatches
          │
          ▼
    GitHub Actions — generate.yml
          │
          ├─ 1. Autentica en GCP via WIF (sin SA keys)
          ├─ 2. Instala claude-code CLI
          ├─ 3. Clona SmartForge-example-template como referencia visual
          ├─ 4. Ejecuta: claude -p "<preamble + prompt del usuario>"
          ├─ 5. Crea repo SmartJob-Latam/sf-{8chars-requirement_id}
          ├─ 6. Push del código generado
          ├─ 7. Activa GitHub Pages
          └─ 8. Reporta "done" + URL a workflow-status
                    │
                    ▼
          https://SmartJob-Latam.github.io/sf-abc12345/
```

En cada paso importante reporta el estado a `workflow-status` para que el frontend SmartForge muestre progreso en tiempo real.

---

## Estructura

```
poc-generator/
├── .github/workflows/
│   └── generate.yml          ← pipeline principal (workflow_dispatch)
├── scripts/
│   └── report_status.sh      ← helper: reporta estado a workflow-status
├── config/
│   └── prompt_preamble.txt   ← instrucciones fijas para Claude Code
└── CLAUDE.md                 ← contexto para Claude Code CLI
```

---

## Cómo dispararlo

### Desde N8N

El campo `ref` determina el ambiente. Nodo HTTP Request en N8N:

```
POST https://api.github.com/repos/SmartJob-Latam/poc-generator/actions/workflows/generate.yml/dispatches
Authorization: Bearer <GH_TOKEN>
Content-Type: application/json

{
  "ref": "develop",   ← DEV  (usa environment: staging  → project smartfps)
  "ref": "main",      ← PROD (usa environment: production → project smartforge-491317)

  "inputs": {
    "prompt":         "Sistema de gestión de inventario con alertas de stock...",
    "requirement_id": "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
    "user_id":        "azure-oid-del-usuario",
    "client_id":      "azure-tid-del-tenant"
  }
}
```

> El workflow selecciona automáticamente el GitHub Environment según el branch:
> `main` → `production` | cualquier otro → `staging`

### Manual (para pruebas)

En GitHub → Actions → **POC Generator — SmartForge** → Run workflow → completar los inputs.

---

## Configuración inicial

### Secrets y variables requeridas

Ir a **GitHub → poc-generator → Settings → Secrets and variables → Actions**.

#### Secrets

| Secret | Descripción | Cómo obtenerlo |
|--------|-------------|----------------|
| `WIF_PROVIDER` | Provider de Workload Identity Federation | Ver sección abajo |
| `WIF_SA` | Email del SA `poc-generator-sa` | Ver sección abajo |
| `GH_TOKEN` | GitHub PAT para crear repos y Pages | Ver sección abajo |
| `WORKFLOW_STATUS_API_KEY` | API key del microservicio workflow-status | Ver sección abajo |

#### Variables (por environment)

| Variable | `staging` (DEV) | `production` (PROD) |
|----------|-----------------|---------------------|
| `WORKFLOW_STATUS_URL` | URL DEV de workflow-status | URL PROD de workflow-status |
| `VERTEX_PROJECT_ID` | `smartfps` | `smartforge-491317` |
| `VERTEX_REGION` | `us-east5` | `us-east5` |

---

### Cómo obtener cada valor

#### `WIF_PROVIDER`

Después del primer `terraform apply` en `smartfps-infra`:

```bash
terraform -chdir=smartfps-infra/terraform output wif_provider
# Resultado: projects/123456789/locations/global/workloadIdentityPools/github-actions-pool/providers/github-provider
```

O directamente desde GCP:

```bash
gcloud iam workload-identity-pools providers describe github-provider \
  --workload-identity-pool=github-actions-pool \
  --location=global \
  --project=smartfps \
  --format="value(name)"
```

---

#### `WIF_SA`

El SA lo crea Terraform. Su email sigue el patrón:

```
poc-generator-sa@<project_id>.iam.gserviceaccount.com
```

Para obtenerlo:

```bash
gcloud iam service-accounts list \
  --project=smartfps \
  --filter="email:poc-generator-sa*" \
  --format="value(email)"
```

---

#### `GH_TOKEN`

GitHub Personal Access Token. Crearlo en **GitHub → Settings → Developer settings → Personal access tokens → Fine-grained tokens**:

- **Resource owner:** SmartJob-Latam
- **Repository access:** All repositories (o solo los `sf-*` si se quiere restringir)
- **Permissions:**
  - `Contents` → Read & write (para crear repos y push)
  - `Pages` → Read & write (para activar GitHub Pages)
  - `Administration` → Read & write (para crear repos en la org)

---

#### `WORKFLOW_STATUS_API_KEY`

Es el valor del secret `workflow-status-api-key` en Secret Manager. Para leerlo:

```bash
gcloud secrets versions access latest \
  --secret=workflow-status-api-key \
  --project=smartfps
```

---

#### `WORKFLOW_STATUS_URL`

La URL pública del Cloud Run service `workflow-status`. Disponible después del primer deploy:

```bash
gcloud run services describe workflow-status \
  --region=us-east4 \
  --project=smartfps \
  --format="value(status.url)"
```

---

## Repos generados

Cada ejecución crea un repo público en `SmartJob-Latam` con el patrón:

```
sf-{primeros 8 chars del requirement_id}
```

Ejemplo: `requirement_id = a1b2c3d4-...` → repo `sf-a1b2c3d4`

El POC queda disponible en:
```
https://SmartJob-Latam.github.io/sf-a1b2c3d4/
```

---

## Infraestructura relacionada

| Recurso | Repo | Descripción |
|---------|------|-------------|
| `poc-generator-sa` | `smartfps-infra` | SA con `roles/aiplatform.user` para Vertex AI |
| WIF binding | `smartfps-infra` | Solo este repo puede impersonar el SA |
| `workflow-status` | `workflow-status` | Microservicio que recibe los reportes de estado |

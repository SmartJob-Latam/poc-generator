# CLAUDE.md — poc-generator

## Qué hace este repo

GitHub Actions pipeline que reemplaza el Cloud Run Job `claude-code-job`.
Recibe un prompt de SmartForge via `workflow_dispatch`, genera un POC visual
con Claude Code CLI y lo publica en GitHub Pages.

**Ventaja vs Cloud Run Job:** cero infraestructura Docker, logs nativos en
GitHub, deploy a Pages integrado, y Node.js disponible sin imagen custom.

## Flujo

```
N8N (etapa POC Generator)
  → POST /repos/SmartJob-Latam/poc-generator/actions/workflows/generate.yml/dispatches
  → GitHub Actions corre generate.yml
      1. Autentica en GCP via WIF (para Vertex AI)
      2. Instala claude-code CLI
      3. Clona SmartForge-example-template como referencia
      4. claude --dangerously-skip-permissions -p "<preamble + prompt>"
      5. Crea repo sf-{8chars-req_id} en SmartJob-Latam
      6. Push del código generado
      7. Activa GitHub Pages
      8. Reporta "done" + URL a workflow-status
```

## Estructura

```
.github/workflows/generate.yml   ← pipeline principal
scripts/report_status.sh         ← helper para reportar a workflow-status
config/prompt_preamble.txt       ← instrucciones fijas para Claude Code
```

## Secrets y variables requeridas (GitHub repo settings)

| Nombre | Tipo | Descripción |
|--------|------|-------------|
| `WIF_PROVIDER` | Secret | Pool WIF de GCP |
| `WIF_SA` | Secret | SA `poc-generator-sa@<project>.iam.gserviceaccount.com` |
| `GH_TOKEN` | Secret | GitHub PAT con permisos repo + pages |
| `WORKFLOW_STATUS_API_KEY` | Secret | API key de workflow-status |
| `WORKFLOW_STATUS_URL` | Var | URL del microservicio workflow-status |
| `VERTEX_PROJECT_ID` | Var | Proyecto GCP para Vertex AI |
| `VERTEX_REGION` | Var | Región Vertex AI (ej: us-east5) |

## Cómo dispara N8N

```http
POST https://api.github.com/repos/SmartJob-Latam/poc-generator/actions/workflows/generate.yml/dispatches
Authorization: Bearer <GH_TOKEN>
Content-Type: application/json

{
  "ref": "main",
  "inputs": {
    "prompt": "<requerimiento del usuario>",
    "requirement_id": "<uuid>",
    "user_id": "<azure-oid>",
    "client_id": "<azure-tid>"
  }
}
```

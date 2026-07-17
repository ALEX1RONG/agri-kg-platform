# agri-kg-platform

**Agri intelligent terminal** — knowledge graph · prompt museum · task center.  
Multi-service monorepo, one Docker Compose stack, one shared PostgreSQL.

[![Stack](https://img.shields.io/badge/stack-FastAPI%20%7C%20React%2019%20%7C%20Postgres%2016-0ea5e9)](https://github.com/ALEX1RONG/agri-kg-platform)
[![Orchestration](https://img.shields.io/badge/deploy-Docker%20Compose-2496ED?logo=docker&logoColor=white)](./docker-compose.yml)
[![License](https://img.shields.io/badge/license-Portfolio%20demo-6b7280)](#)

> Portfolio / interview demo: fully reproducible locally. Production ships via private CI and encrypted images. **This repo contains no real secrets.**

---

## Why this exists

Field decisions often live in spreadsheets, chat groups, and oral know-how. This project brings three capabilities into one terminal:

1. **Structured crop knowledge** — Obsidian agronomy docs → graph nodes / farm tasks / moisture rules  
2. **Environment vs stage checks** — enter temp & moisture, match NORM / ADVICE / ALERT standards, attach stage task lists  
3. **Field task closed loop** — project → village → plot → flow topology (yes/no branches), built like an ops console rather than a slide deck  

Useful in interviews for: **full-stack delivery + domain modeling + graph UX + a demoable business loop**.

---

## Screenshots

### Terminal home

![Home](docs/screenshots/01-home.png)

Module entries: agri knowledge graph · prompt museum · task center · external workbenches (drone report / data platform / field lab).

### Agri knowledge graph (all seeds)

![Agri KG](docs/screenshots/02-agri-kg.png)

- Combined corn / sunflower / rice tree: `All seeds → crop → use → S-stage → tasks`  
- Corn also has moisture sub-stages (VE–R6) and 31 matching rules  
- Pick seed & stage → fill env metrics → **Run match**

### Task center

![Task Center](docs/screenshots/03-task-center.png)

![Task list](docs/screenshots/05-task-flow.png)

Project → village → routine / preventive / emergency → plot-scoped task cards (progress, crew, status).

### Prompt museum

![Prompt Library](docs/screenshots/04-prompt-library.png)

Fill-frame templates for weather / soil / pest / spore / PTZ devices: System + User + output skeleton. Emphasis: **filler, not writer**.

---

## Architecture

```mermaid
flowchart TB
  subgraph browser [Browser]
    WEB[Vite React 19]
  end
  subgraph compose [Docker Compose]
    WEB --> API[core api]
    WEB --> AGRI[agri-api]
    WEB --> FLOW[flow-api]
    WEB --> PLIB[plib-api]
    API --> DB[(PostgreSQL 16)]
    AGRI --> DB
    FLOW --> DB
    PLIB --> DB
    SCHEMA[agri / flow / plib schema jobs] --> DB
  end
```

| Service | Role |
|---------|------|
| `web` | Terminal shell + graph / task / prompt UI |
| `agri-api` | Knowledge-graph JSON, scenario match, overview stats |
| `flow-api` | Task center: project / village / category / flow runs |
| `plib-api` | Prompt catalog and bodies |
| `db` | **One Postgres for the whole monorepo** (schema isolation, no second DB) |

Agri layering: `ods` master data / `dws` standard rules / `ads` match audit; versioned migrations + seed ledger.

---

## Tech stack

| Layer | Choice |
|-------|--------|
| API | Python 3.12 · FastAPI · asyncpg / Pydantic v2 |
| Web | TypeScript · Vite · React 19 · pnpm · force-graph |
| DB | PostgreSQL 16 · JSONB predicates (`metric_satisfies`) |
| Orchestration | Docker Compose only |
| Knowledge source | Obsidian Markdown → sync scripts → SQL seeds |

---

## Highlights (interview talking points)

- **Docs as knowledge base**: agronomy Markdown parsed into Postgres; corn moisture rules + sunflower/rice management-stage tasks  
- **All-seeds graph**: browse three crops in one view; narrow by use / stage when matching  
- **Rules evaluated in the DB**: NORM / ADVICE / ALERT via Postgres JSONB functions; API orchestrates results and task attachment  
- **Task-center closed loop**: nested routes + yes/no flow branches + loose plot metadata linking  
- **Engineering discipline**: env-driven config, single Postgres, file headers / SRP, demo-vs-live boundary documented  

---

## Quick start

### Prerequisites

- Docker Desktop / Docker Compose  
- Local ports: web `5173`; API host ports from `.env`  

### Run

```bash
git clone https://github.com/ALEX1RONG/agri-kg-platform.git
cd agri-kg-platform
cp .env.example .env
# Edit .env: set local POSTGRES_* and optional AI keys (names only in example — never commit real values)

docker compose up -d --build
```

Open: **http://127.0.0.1:5173/**

| Path | Description |
|------|-------------|
| `/` | Terminal home |
| `/agri` | Knowledge graph + scenario match |
| `/task-center` | Task-center demo loop |
| `/prompt-library` | Prompt museum |

Health checks (ports depend on your `.env`):

```bash
curl -s http://127.0.0.1:8000/health
curl -s http://127.0.0.1:18080/health
```

### Common ops

```bash
# Re-run agri migrations / seeds (ledger dedupes)
docker compose run --rm agri-schema

# Regenerate sunflower/rice seed from local Obsidian docs (path must exist on your machine)
python3 apps/agri-kg/scripts/sync_sunflower_rice.py
```

---

## Repository layout (excerpt)

```text
apps/
  agri-kg/          # Graph API · migrations · seeds · doc sync scripts
  task-center/      # Flow API · tc schema seeds
  prompt-library/   # Prompt API · fill-frame content
  web/              # React terminal
  api/              # Shell health API
deploy/             # Schema images · packaging scripts (no secrets)
docs/
  screenshots/      # README screenshots
  DEMO_VS_LIVE.md   # Demo vs live boundary
docker-compose.yml
.env.example        # Variable names and placeholders only
```

---

## Security & privacy

This is a **public portfolio** repo. Intentionally excluded:

- `.env` / real API keys / DB passwords  
- OCI decrypt `*.key`, `secrets/`  
- Local config docs that hold production credentials  

Use `.env.example` only. Production secrets live in on-server env files and **never** on GitHub.

---

## Author

**ALEX1RONG** — full-stack / agri AI applications  

- GitHub: [github.com/ALEX1RONG/agri-kg-platform](https://github.com/ALEX1RONG/agri-kg-platform)

Stars welcome. Interview-friendly: `docker compose up` and walk through the demos live.

---

## License

Portfolio / interview demo. Business data and production secrets are out of scope for this repository.

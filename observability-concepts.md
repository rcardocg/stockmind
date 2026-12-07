# Observability — StockMind Interview Reference

> **Stack:** Flutter (Dart) + Supabase (PostgREST / PostgreSQL) + Riverpod  
> **Modules:** Warehouse (stock lifecycle) · Clinic (appointments, inpatient census, referrals)  
> **Current state:** `lib/utils/app_logger.dart` exists (debugPrint only, debug builds). No remote telemetry yet — the file itself says "NEXT PHASE: Sentry/Crashlytics".

---

## 1. Three Pillars — Metrics, Logs, Traces

### Metrics
Numeric time-series data aggregated over time. They answer "how much / how fast / how often" and are cheap to query at scale because they are pre-aggregated.

**Interview sentence:** "Metrics tell me the shape of the system over time — I use them to spot trends, set thresholds, and page on-call."

| | Example |
|---|---|
| **Warehouse** | `stockmind.warehouse.operation.count` — incremented every time a `lote_entrada` or `lote_salida` wizard completes. Tells you throughput per branch per hour. |
| **Clinic** | `stockmind.clinic.beds.occupied` — a gauge read from `SELECT count(*) FROM hospitalizaciones WHERE is_active = true AND sucursal_id = $1`. Tells you census pressure. |

### Logs
Timestamped, unstructured or structured text records. They answer "what exactly happened, and when." Best for debugging a specific event after a metric fired an alert.

**Interview sentence:** "Logs give me the narrative — when a metric says something broke, logs tell me which request, which user, and what the error message was."

| | Example |
|---|---|
| **Warehouse** | `SupabaseService` calls `AppLogger.log('InventoryService', 'inventario_operar called')` before every RPC. In production this should be a structured JSON line: `{"ts":"…","level":"info","module":"warehouse","operation":"inventario_operar","sucursal_id":"branch-01"}`. |
| **Clinic** | `appointments_screen.dart:333` calls `AppLogger.error('AppointmentsScreen', e)` on failure. `chivo_repository.dart` currently has zero logging — a gap to flag in the interview. |

### Traces
A tree of time-stamped spans that follow a single request through every service it touches. They answer "where did my request spend its time?"

**Interview sentence:** "A trace shows me the full journey of one request across every hop — I can pinpoint which service added latency without guessing."

| | Example |
|---|---|
| **Warehouse** | QR scan → `consultar_qr` RPC → `inventario_operar` RPC. Three spans; the root span starts when the user taps the camera button in `qr_scanner_screen.dart`. |
| **Clinic** | Appointment created → `registrar_consulta` RPC → `responder_referencia` RPC. Three spans showing the full patient handoff chain. |

---

## 2. Golden Signals

### Latency — how long requests take
**Interview sentence:** "Latency is the time from request to response; I always measure the distribution, never just the average."

| | Example |
|---|---|
| **Warehouse** | Duration of `inventario_operar` RPC call in `inventory_flow_repository.dart`. Normal < 300 ms; a slow Postgres lock pushes it to 2 s. |
| **Clinic** | Time to load the referral inbox via `referencias_medico` RPC in `referral_repository.dart`. Varies by how many pending referrals a branch has. |

### Traffic — how much demand the system is under
**Interview sentence:** "Traffic is my baseline — I need it to know if an error spike is real or just proportional to load."

| | Example |
|---|---|
| **Warehouse** | `lote_entrada` + `lote_salida` wizard completions per hour per branch. |
| **Clinic** | `citas` inserts per day per `especialidad_id`. |

### Errors — rate of failed requests
**Interview sentence:** "Error rate tells me if the system is actually broken, as opposed to just slow."

| | Example |
|---|---|
| **Warehouse** | `PostgrestException` caught in `lote_entrada_screen.dart` and `lote_salida_screen.dart`; `_error` state shown to the user. |
| **Clinic** | RPC failure in `referral_repository.dart → responder_referencia`; also `_error` in `chivo_patient_screen.dart` for any census write. |

### Saturation — how full the system is
**Interview sentence:** "Saturation is the leading indicator — I want to know I'm about to run out of capacity before I actually do."

| | Example |
|---|---|
| **Warehouse** | `lecturas_peso` sensor events per minute vs processing rate; also shelf occupancy (`estanterias`) vs registered stock. |
| **Clinic** | `camas` occupied / total per branch; pending `solicitudes_insumos` queue depth. |

---

## 3. Percentiles — p95, p99, and Why Averages Hide Slow Requests

### Why averages lie

Imagine 1 000 warehouse `inventario_operar` calls in one minute:  
- 999 complete in 50 ms  
- 1 call holds a Postgres row lock and takes 10 000 ms  

Average = (999 × 50 + 10 000) / 1 000 = **60 ms** — looks fine.  
p99 = **10 000 ms** — the 1 % of users who hit the slow path are waiting 10 seconds.

The average tells you nothing is wrong. The p99 tells you there is a problem affecting real users.

### p95 vs p99

| Percentile | Meaning | When to use |
|---|---|---|
| p95 | 95 % of requests finish at or below this time | General SLO targets; most users |
| p99 | 99 % of requests finish at or below this time | Tail-latency alerting; worst-case user experience |
| p999 | 99.9 % | High-stakes paths (payment, auth) |

**Interview sentence:** "I use p99 for alerting because averages are mathematically guaranteed to hide the worst experiences your users are having."

| | Example |
|---|---|
| **Warehouse** | p99 of `inventario_operar` distribution. The average looks fast because most operations are simple reads; the p99 catches the rare stock-in that triggers a shelf re-index. |
| **Clinic** | p95 of `referencias_medico` load time. Most branches load in < 500 ms, but a branch with 200 open referrals can spike to 4 s. The average across all branches masks this. |

---

## 4. Metric Types — Count, Gauge, Distribution

### Count (monotonically increasing counter)
Resets to zero on restart. Rate is derived by the backend (`count / time`).

**Interview sentence:** "A count tells me how many times something happened; I query it as a rate to get throughput."

| | Example |
|---|---|
| **Warehouse** | `stockmind.warehouse.operation.count` — tags: `operation:ingreso|egreso`, `sucursal_id:branch-01`, `success:true|false` |
| **Clinic** | `stockmind.clinic.appointment.count` — tags: `estado:pendiente|atendida|cancelada`, `especialidad_id:X` |

### Gauge (current value, can go up or down)
Sampled at collection time. No rate derivation needed.

**Interview sentence:** "A gauge answers 'how many right now' — stock level, active patients, open connections."

| | Example |
|---|---|
| **Warehouse** | `stockmind.warehouse.stock.level` — `SELECT sum(stock_actual) FROM inventario WHERE sucursal_id = $1 GROUP BY producto_id`. Tags: `producto_id`, `sucursal_id`. |
| **Clinic** | `stockmind.clinic.beds.occupied` — `SELECT count(*) FROM hospitalizaciones WHERE is_active = true`. Tags: `sucursal_id`. |

### Distribution (histogram / summary)
Records the full value distribution. Enables percentile queries server-side.

**Interview sentence:** "A distribution lets me query any percentile after the fact without pre-committing to p95 vs p99."

| | Example |
|---|---|
| **Warehouse** | `stockmind.warehouse.operation.duration` — measured from `_busy = true` to `_busy = false` in `lote_entrada_screen.dart`. |
| **Clinic** | `stockmind.clinic.referral.load.duration` — time from navigation to `referencias_medico` RPC returning. |

---

## 5. Tags and Cardinality

Tags are key-value pairs attached to every metric data point. They let you slice and filter.

### Good tags (low, bounded cardinality)

| Tag | Values | Why it's safe |
|---|---|---|
| `module` | `warehouse`, `clinic` | 2 values |
| `operation` | `ingreso`, `egreso`, `consultar_qr`, `inventario_operar`, … | ~10 values |
| `sucursal_id` | branch UUIDs | bounded by number of branches (tens) |
| `success` | `true`, `false` | 2 values |
| `estado` | `pendiente`, `atendida`, `cancelada` | ~5 values |
| `especialidad_id` | specialty UUIDs | bounded by org's specialties |

### Bad tags (high / unbounded cardinality)

| Tag | Why it's dangerous |
|---|---|
| `expediente` | One value per patient — millions of unique tag values → Datadog custom metric explosion |
| `hospitalizacion_id` | UUID per hospitalization — same problem |
| `cita_id` | UUID per appointment — unbounded |
| `user_id` | UUID per user — breaks aggregation; each user becomes its own metric series |

**Interview sentence:** "High-cardinality tags create one metric series per unique value — a tag with a million unique values creates a million metric series, which breaks billing and query performance."

**Rule of thumb:** If the number of distinct values could grow with the number of patients or transactions, it is not a tag — put it in a log field or a trace attribute where it belongs.

---

## 6. Alerts, Thresholds, and Evaluation Windows

An alert fires when a metric crosses a threshold for a sustained evaluation window.

| Term | Meaning |
|---|---|
| **Threshold** | The numeric value that triggers the alert |
| **Evaluation window** | How much time to look back when checking the threshold |
| **Condition** | `avg`, `sum`, `max`, `min`, or a percentile over the window |
| **Recovery** | Threshold below which the alert resolves |

### Static threshold
Simple; good when the expected range is known and stable.

| | Example |
|---|---|
| **Warehouse** | Error rate on `inventario_operar` > 5 % over a 5-minute window → alert on-call. Recovery at < 2 %. |
| **Clinic** | p95 of `referencias_medico` load > 30 000 ms over 15 minutes → alert. The window is longer because referral load is bursty at shift changes. |

### Anomaly detection
Fires when the metric deviates from its historical baseline, even if it stays below a static threshold. Useful for traffic drops.

| | Example |
|---|---|
| **Warehouse** | `lote_entrada` completions drop to 0 for 10 minutes during business hours — might mean the wizard is broken, not that demand fell. |
| **Clinic** | Appointment creation rate drops 70 % vs same time last week — could be a UI bug in `add_patient_screen.dart` or auth failure. |

**Interview sentence:** "I set the evaluation window long enough to avoid flapping on transient spikes, but short enough to catch real outages before users start calling."

---

## 7. SLOs and Error Budgets

### Definitions

| Term | Definition |
|---|---|
| **SLI** (Service Level Indicator) | The metric being measured, e.g. `success_count / total_count` |
| **SLO** (Service Level Objective) | The target, e.g. ≥ 99.5 % success over 30 days |
| **Error budget** | The allowed failure headroom = `(1 − SLO) × window` |
| **SLA** | A contractual SLO with business consequences if breached |

### Warehouse SLO

- **Operation:** Stock-in wizard (`inventario_operar` RPC)
- **SLI:** `successful_operations / total_operations` over rolling 30 days
- **SLO target:** 99.5 %
- **Error budget:** 0.5 % × 30 days × 24 h × 60 min = **216 minutes** of allowed failures per month
- **Policy:** Freeze risky deploys when < 20 % of budget remains

### Clinic SLO

- **Operation:** Appointment booking (insert into `citas`)
- **SLI:** `successful_inserts / total_insert_attempts`
- **SLO target:** 99.9 %
- **Error budget:** 0.1 % × 30 days × 1 440 min = **43.2 minutes** per month
- **Policy:** Any deploy that burns > 30 min of budget in one day triggers a rollback review

**Interview sentence:** "The error budget is not a target to hit — it's a risk budget. When you're burning it fast, you stop shipping features and fix reliability."

---

## 8. Distributed Tracing and Trace Context

### How trace context propagates in this stack

```
Flutter client
  → HTTP request to PostgREST
      header: x-trace-id: <uuid>
      header: x-span-id: <uuid>
  → PostgREST executes SQL function
      SET LOCAL app.current_trace_id = '<uuid>';   -- session variable
  → PL/pgSQL function runs
      can emit: INSERT INTO trace_events(trace_id, span, duration) ...
```

No native OpenTelemetry support in Supabase/PostgREST today, but the pattern above is achievable with a custom HTTP client wrapper in Flutter and a Postgres trigger/function.

### Warehouse trace — QR scan to stock operation

```
[root] warehouse.qr_scan                 0 ms
  [child] warehouse.consultar_qr         12 ms   ← resolves QR to inventario record
    [child] warehouse.inventario_operar  280 ms  ← executes ingreso/egreso
```

Spans live in `qr_scanner_screen.dart` (root), `inventory_flow_repository.dart:resolveQr` (child 1), `inventory_flow_repository.dart:execute` (child 2).

### Clinic trace — referral acceptance

```
[root] clinic.referral.view_inbox        0 ms
  [child] clinic.referencias_medico      340 ms  ← loads inbox
  [child] clinic.referral.respond        95 ms   ← responder_referencia RPC
    [child] clinic.paciente_medicos.link 18 ms   ← INSERT into paciente_medicos
```

**Interview sentence:** "Distributed tracing lets me see that a 500 ms referral response was actually 340 ms of database query and 95 ms of network, not 500 ms of my code."

---

## 9. Event-Driven Basics

### `solicitudes_insumos` as a durable queue

The clinic creates a supply request; the warehouse fulfils it. The table acts as a message queue:

```
Estado machine:
  pendiente  →  entregado   (warehouse delivered)
             →  rechazado   (warehouse rejected)
```

| Queue concept | Mapping in this project |
|---|---|
| **Producer** | `solicitar_insumo_screen.dart` → INSERT into `solicitudes_insumos` |
| **Consumer** | `solicitudes_screen.dart` (warehouse side) → UPDATE estado |
| **Message** | A row with `sucursal_origen_id`, `producto_id`, `cantidad`, `estado`, `created_at` |
| **At-least-once delivery** | The row persists until estado changes; if the warehouse app crashes, the row is still there on restart |
| **Dead-letter queue** | Rows stuck in `pendiente` past an SLA (e.g. 4 hours) → alert fires; a DLQ would be a separate table or status `vencido` |
| **Consumer lag** | `SELECT count(*) FROM solicitudes_insumos WHERE estado = 'pendiente' AND created_at < now() - interval '1h'` |

### Supabase Realtime as lightweight pub/sub

Supabase Realtime can push Postgres WAL changes to connected clients. This project currently does not use it (all data is pull-based), but it would be the natural event bus for live census updates:

```dart
supabase.channel('hospitalizaciones')
  .onPostgresChanges(
    event: PostgresChangeEvent.all,
    schema: 'public',
    table: 'hospitalizaciones',
    callback: (payload) => _reload(),
  )
  .subscribe();
```

**Interview sentence:** "At-least-once delivery means the system guarantees a message will be processed at least once, so consumers must be idempotent — processing the same message twice should have the same result as processing it once."

---

## 10. Infrastructure as Code — Terraform

### Core concepts

| Term | Meaning |
|---|---|
| **Provider** | Plugin that knows how to talk to a cloud/SaaS API (e.g. `hashicorp/datadog`) |
| **Resource** | A managed object declared in HCL — Terraform creates, updates, or destroys it |
| **State** | `terraform.tfstate` — Terraform's record of what it has created; must be shared (S3 or Terraform Cloud) |
| **Plan** | `terraform plan` — shows what Terraform *would* do, with no changes applied |
| **Apply** | `terraform apply` — applies the plan and updates state |

### This project already has IaC

`database/migrations/` holds SQL migration files — these are infrastructure as code for the database schema. The same principle: declarative, version-controlled, applied in order.

**Interview sentence:** "Terraform lets me manage cloud resources the same way I manage code — version-controlled, reviewed in a PR, and applied with a plan step so I see changes before they happen."

---

## 11. Implementation

> Steps are ordered: local first, then cloud. No code changes are required to the Flutter app for this document.

---

### Step 1 — Local setup with Docker

**New files to add to the project:**

```
docker-compose.yml          ← orchestrates all local services
load/load.sh                ← generates synthetic traffic against the API
infra/terraform/
  main.tf
  variables.tf
  outputs.tf
  terraform.tfvars.example
```

**`docker-compose.yml`**

```yaml
version: "3.9"
services:
  # Supabase local stack (official)
  db:
    image: supabase/postgres:15.1.0.147
    environment:
      POSTGRES_PASSWORD: postgres
    ports:
      - "5432:5432"

  rest:
    image: postgrest/postgrest:v12.0.2
    environment:
      PGRST_DB_URI: postgres://postgres:postgres@db:5432/postgres
      PGRST_DB_SCHEMA: public
      PGRST_DB_ANON_ROLE: anon
      PGRST_JWT_SECRET: super-secret-jwt-token-for-local-dev-only
    ports:
      - "3000:3000"
    depends_on:
      - db

  # Datadog Agent
  datadog-agent:
    image: datadog/agent:7
    environment:
      DD_API_KEY: "${DD_API_KEY}"          # from .env, never hardcoded
      DD_SITE: datadoghq.com
      DD_DOGSTATSD_NON_LOCAL_TRAFFIC: "true"
      DD_APM_ENABLED: "true"
      DD_LOGS_ENABLED: "true"
      DD_LOGS_CONFIG_CONTAINER_COLLECT_ALL: "true"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - /proc/:/host/proc/:ro
      - /sys/fs/cgroup/:/host/sys/fs/cgroup:ro
    ports:
      - "8125:8125/udp"   # DogStatsD
      - "8126:8126"       # APM

  # Load generator
  load:
    build: ./load
    environment:
      API_URL: http://rest:3000
      JWT: "${LOCAL_JWT}"
    depends_on:
      - rest
```

**`load/load.sh`** (synthetic traffic, no real data)

```bash
#!/usr/bin/env bash
# Generates synthetic warehouse and clinic API calls for local testing.
# Uses placeholder IDs — no real patient or inventory data.
API="${API_URL:-http://localhost:3000}"
AUTH="Authorization: Bearer ${JWT}"

while true; do
  # Warehouse: simulate a stock-in RPC
  curl -s -X POST "$API/rpc/inventario_operar" \
    -H "$AUTH" -H "Content-Type: application/json" \
    -d '{"p_accion":"ingreso","p_producto_id":"00000000-0000-0000-0000-000000000001","p_cantidad":10}' \
    > /dev/null

  # Clinic: list active hospitalizations
  curl -s "$API/hospitalizaciones?is_active=eq.true&limit=1" \
    -H "$AUTH" > /dev/null

  sleep 0.5
done
```

---

### Step 2 — Instrumentation

#### Flutter client — `datadog_flutter_plugin`

Add to `pubspec.yaml` (dev environment only — do not change production code per AGENTS.md rules):

```yaml
dependencies:
  datadog_flutter_plugin: ^2.4.0
```

Initialize in `main.dart` before `runApp`:

```dart
await DatadogSdk.instance.initialize(
  DatadogConfiguration(
    clientToken: AppEnv.datadogClientToken,  // from .env
    env: AppEnv.environment,                  // 'local', 'prod'
    site: DatadogSite.us1,
    nativeCrashReportEnabled: true,
    loggingConfiguration: DatadogLoggingConfiguration(),
    rumConfiguration: DatadogRumConfiguration(
      applicationId: AppEnv.datadogRumAppId,
    ),
  ),
);
```

#### AppLogger — upgrade to structured JSON

Replace `debugPrint` output in `lib/utils/app_logger.dart` with structured fields:

```dart
// Current:   debugPrint('[STOCKMIND] [INFO] $tag: $message');
// Target:
final entry = jsonEncode({
  'ts': DateTime.now().toIso8601String(),
  'level': 'info',
  'module': tag,
  'message': message,
  // NEVER include: patient name, expediente, diagnostico, medico name
});
// In prod: DatadogSdk.instance.logs.logger.info(message, attributes: {...});
// In debug: debugPrint(entry);
```

#### Metric names and tags

| Metric | Type | Tags |
|---|---|---|
| `stockmind.warehouse.operation.count` | count | `operation`, `sucursal_id`, `success` |
| `stockmind.warehouse.operation.duration` | distribution | `operation`, `sucursal_id` |
| `stockmind.warehouse.stock.level` | gauge | `sucursal_id` |
| `stockmind.clinic.appointment.count` | count | `estado`, `especialidad_id`, `sucursal_id` |
| `stockmind.clinic.beds.occupied` | gauge | `sucursal_id` |
| `stockmind.clinic.referral.load.duration` | distribution | `sucursal_id` |
| `stockmind.clinic.solicitud.pending.count` | gauge | `sucursal_id` |

#### Log fields (always safe to include)

```
ts, level, module (warehouse|clinic), operation, sucursal_id,
error_code, http_status, rpc_name, duration_ms
```

#### Log fields to NEVER include

```
paciente_nombre, expediente, diagnostico, medico_nombre,
any free-text clinical note, any UUID that maps 1:1 to a person
```

#### Span names

```
warehouse.qr_scan
warehouse.consultar_qr
warehouse.inventario_operar
clinic.referencias_medico
clinic.referral.respond
clinic.censo.load
clinic.chivo.write
```

#### PostgreSQL — `pg_stat_statements`

Already enabled in Supabase. Query slow RPCs without any new tooling:

```sql
SELECT query, calls, mean_exec_time, p99_exec_time
FROM pg_stat_statements
WHERE query ILIKE '%inventario_operar%'
ORDER BY mean_exec_time DESC
LIMIT 20;
```

---

### Step 3 — Datadog Monitors

**Monitor 1 — Warehouse error rate**
```
sum:stockmind.warehouse.operation.count{success:false}.as_rate()
/
sum:stockmind.warehouse.operation.count{*}.as_rate()
> 0.05
```
Threshold: 5 % · Window: 5 min · Notify: on-call channel

**Monitor 2 — Clinic referral p95 latency**
```
p95:stockmind.clinic.referral.load.duration{*} > 30000
```
Threshold: 30 000 ms (30 s) · Window: 15 min · Notify: clinic ops

**Monitor 3 — Bed saturation**
```
avg:stockmind.clinic.beds.occupied{*}
/
avg:stockmind.clinic.beds.total{*}
> 0.90
```
Threshold: 90 % · Window: 10 min · Notify: branch manager + on-call

---

### Step 4 — Dashboard widgets

| Widget | Query | Purpose |
|---|---|---|
| Timeseries | `sum:stockmind.warehouse.operation.count{*} by {sucursal_id}.as_rate()` | Throughput by branch |
| Timeseries | `p99:stockmind.warehouse.operation.duration{*} by {operation}` | Tail latency by operation |
| Gauge | `avg:stockmind.clinic.beds.occupied{*} / avg:stockmind.clinic.beds.total{*} * 100` | Census occupancy % |
| Toplist | `avg:stockmind.clinic.referral.load.duration{*} by {sucursal_id}` | Slowest branches |
| Log stream | `source:stockmind level:error` | Live error feed |
| SLO widget | Warehouse stock-in SLO (99.5 %) | Error budget burn rate |

---

### Step 5 — Terraform

**File structure**

```
infra/terraform/
  main.tf                   ← providers + resources
  variables.tf              ← input variable declarations
  outputs.tf                ← monitor IDs, dashboard URL
  terraform.tfvars.example  ← placeholder values (commit this)
  .gitignore                ← ignore terraform.tfvars (real secrets)
```

**`variables.tf`**

```hcl
variable "datadog_api_key" {
  description = "Datadog API key"
  type        = string
  sensitive   = true
}

variable "datadog_app_key" {
  description = "Datadog application key"
  type        = string
  sensitive   = true
}

variable "environment" {
  description = "Deployment environment (local, staging, prod)"
  type        = string
  default     = "prod"
}
```

**`terraform.tfvars.example`**

```hcl
datadog_api_key = "REPLACE_WITH_YOUR_API_KEY"
datadog_app_key = "REPLACE_WITH_YOUR_APP_KEY"
environment     = "prod"
```

**`main.tf`**

```hcl
terraform {
  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.39"
    }
  }

  # State stored remotely — never store locally for team projects
  backend "s3" {
    bucket = "stockmind-terraform-state"
    key    = "datadog/terraform.tfstate"
    region = "us-east-1"
  }
}

provider "datadog" {
  api_key = var.datadog_api_key
  app_key = var.datadog_app_key
}

# ── Monitor 1: Warehouse error rate ──────────────────────────────────────────
resource "datadog_monitor" "warehouse_error_rate" {
  name    = "[StockMind] Warehouse operation error rate > 5%"
  type    = "metric alert"
  message = "Warehouse RPCs are failing. Check inventario_operar logs. @oncall-warehouse"

  query = <<-EOQ
    sum(last_5m):
      sum:stockmind.warehouse.operation.count{success:false,env:${var.environment}}.as_rate()
      /
      sum:stockmind.warehouse.operation.count{env:${var.environment}}.as_rate()
    > 0.05
  EOQ

  monitor_thresholds {
    critical = 0.05
    warning  = 0.03
  }

  tags = ["env:${var.environment}", "module:warehouse", "team:backend"]
}

# ── Monitor 2: Referral p95 latency ──────────────────────────────────────────
resource "datadog_monitor" "referral_latency" {
  name    = "[StockMind] Referral inbox p95 > 30s"
  type    = "metric alert"
  message = "Referral inbox is slow. Check referencias_medico RPC and DB indexes. @oncall-clinic"

  query = <<-EOQ
    p95(last_15m):
      avg:stockmind.clinic.referral.load.duration{env:${var.environment}}
    > 30000
  EOQ

  monitor_thresholds {
    critical = 30000
    warning  = 15000
  }

  tags = ["env:${var.environment}", "module:clinic", "team:backend"]
}

# ── Monitor 3: Bed saturation ─────────────────────────────────────────────────
resource "datadog_monitor" "bed_saturation" {
  name    = "[StockMind] Bed occupancy > 90%"
  type    = "metric alert"
  message = "Hospital census is near capacity. Alert branch manager. @oncall-clinic"

  query = <<-EOQ
    avg(last_10m):
      avg:stockmind.clinic.beds.occupied{env:${var.environment}}
      /
      avg:stockmind.clinic.beds.total{env:${var.environment}}
    > 0.90
  EOQ

  monitor_thresholds {
    critical = 0.90
    warning  = 0.80
  }

  tags = ["env:${var.environment}", "module:clinic", "team:ops"]
}

# ── Dashboard ─────────────────────────────────────────────────────────────────
resource "datadog_dashboard" "stockmind_overview" {
  title       = "StockMind — System Overview"
  layout_type = "ordered"

  widget {
    timeseries_definition {
      title = "Warehouse operation rate by branch"
      request {
        q            = "sum:stockmind.warehouse.operation.count{env:${var.environment}} by {sucursal_id}.as_rate()"
        display_type = "line"
      }
    }
  }

  widget {
    timeseries_definition {
      title = "Referral load p99 by branch"
      request {
        q            = "p99:stockmind.clinic.referral.load.duration{env:${var.environment}} by {sucursal_id}"
        display_type = "line"
      }
    }
  }

  widget {
    query_value_definition {
      title = "Bed occupancy %"
      request {
        q          = "avg:stockmind.clinic.beds.occupied{env:${var.environment}} / avg:stockmind.clinic.beds.total{env:${var.environment}} * 100"
        aggregator = "avg"
      }
    }
  }
}
```

**`outputs.tf`**

```hcl
output "warehouse_monitor_id" {
  value = datadog_monitor.warehouse_error_rate.id
}

output "dashboard_url" {
  value = "https://app.datadoghq.com/dashboard/${datadog_dashboard.stockmind_overview.id}"
}
```

**Apply workflow**

```bash
# Secrets come from environment, never from the terminal history
export TF_VAR_datadog_api_key="$(pass datadog/api_key)"
export TF_VAR_datadog_app_key="$(pass datadog/app_key)"

cd infra/terraform
terraform init      # download providers, configure backend
terraform plan      # review: 3 monitors + 1 dashboard to create
terraform apply     # create resources; updates state in S3
```

---

### Step 6 — Cloud deployment (AWS, cheapest path)

**Resources**

| Resource | Purpose | Approx. cost |
|---|---|---|
| ECS Fargate (1 task, 0.25 vCPU / 512 MB) | Flutter web build served via nginx | ~$10/mo |
| RDS Postgres t3.micro (or keep Supabase Cloud) | Database | ~$15/mo or $0 (Supabase free tier) |
| Datadog Agent (ECS sidecar container) | Metrics + logs + APM | Included in Datadog plan |
| ALB | HTTPS termination | ~$18/mo |
| S3 (Terraform state) | State backend | < $1/mo |

**Cost risks**
- NAT Gateway: ~$32/mo if the ECS task needs outbound internet via VPC
- RDS storage: auto-grows; set a max storage threshold
- Datadog custom metrics: each unique tag combination = one metric series; keep cardinality low

**Teardown**
```bash
terraform destroy           # removes all Datadog resources
aws ecs delete-service ...  # or via terraform if ECS is in state
aws rds delete-db-instance --skip-final-snapshot ...
```
Always create an RDS snapshot before destroying.

---

### Step 7 — Other tools

| Tool | Why it fits this project |
|---|---|
| **`pg_stat_statements`** | Already enabled in Supabase Postgres. Surfaces the slowest SQL queries (including RPC internals) with zero instrumentation. First place to look when a Datadog distribution shows high p99. |
| **Supabase Realtime** | Natural event bus for census updates and supply request state changes. Would replace the current poll-on-navigate pattern in the app. Maps directly to the event-driven / consumer-lag concepts. |
| **Sentry** | The `app_logger.dart` comment explicitly names it as the next phase. Catches unhandled Flutter exceptions with full stack traces; works in release builds (unlike `debugPrint`). |
| **`database/tests/*.py`** | Python preflight scripts already in the repo. Can be run as a Terraform `null_resource` or a GitHub Actions step to validate Supabase schema before each deploy. |

---

## 12. Three Monitors — Quick Reference

| # | Name | Query (abbreviated) | Threshold | Window | Why it matters |
|---|---|---|---|---|---|
| 1 | Warehouse error rate | `error_ops.rate / total_ops.rate` | > 5 % | 5 min | Broken stock-in means inventory data diverges from physical reality immediately |
| 2 | Referral inbox p95 latency | `p95(referral.load.duration)` | > 30 000 ms | 15 min | Slow referral inbox delays patient handoffs between branches |
| 3 | Bed occupancy | `beds.occupied / beds.total` | > 90 % | 10 min | Leading indicator of census overflow; allows proactive patient transfers |

---

## 13. SLO — Warehouse Stock-In

| Field | Value |
|---|---|
| **Operation** | Stock-in wizard (`inventario_operar` RPC) |
| **SLI** | `successful_calls / total_calls` over rolling 30 days |
| **SLO target** | 99.5 % |
| **Error budget** | 0.5 % × 30 d = **216 minutes** per month |
| **Burn rate alert** | Fire when budget burns > 5 % in 1 hour (fast burn) |
| **Policy** | No risky deploys when < 20 % of budget remains |

---

## 14. 3-Minute Spoken Walkthrough

> Read aloud at a measured pace — roughly 150 words per minute.

---

StockMind is a management system used by clinics. It has two main sides. The warehouse side lets staff receive stock, dispatch supplies, and track inventory in real time using QR codes. The clinic side manages appointments, tracks hospitalized patients in a census screen, and handles referrals when a patient needs to transfer between branches.

The app talks to a Supabase backend — that's PostgreSQL exposed through a REST API. Every action, like recording a stock delivery or accepting a referral, is an HTTP call to a database function. There is no message queue between services today; instead, supply requests from the clinic sit in a database table that the warehouse side reads and updates.

For instrumentation, I would add a Datadog agent alongside the backend. On the Flutter client I would use the Datadog Flutter plugin to capture request durations and errors. Every API call already goes through a service layer, so I can wrap those calls to emit a metric — specifically, a distribution so I can query any percentile after the fact.

The three metrics I would start with are: the error rate on the stock-in operation, the p95 load time for the referral inbox, and a gauge for bed occupancy. I would set monitors on all three. The stock-in monitor has a short five-minute window because a broken stock-in immediately corrupts inventory counts. The referral monitor has a longer window because load is bursty at shift changes, and I do not want it to page on-call every morning.

For logs, the app already has a custom logger, but it only writes to the debug console. I would upgrade it to emit structured JSON with fields like module, operation, branch ID, and error code — but never any patient-identifying information.

If a production alert fires, my debug path would be: open the Datadog dashboard, look at the error rate timeseries to see when it started, switch to the trace view to find the slowest or failing requests, then open the logs filtered by that trace ID to read the exact error message. If the trace shows the time was spent inside Postgres, I would check `pg_stat_statements` for the specific RPC to find locking or missing indexes.

---

## 15. Five Interview Questions

**Q1: What observability does this app have today?**

It has a custom `AppLogger` class in `lib/utils/app_logger.dart` with three methods: `log`, `error`, and `warning`. All three emit via Flutter's `debugPrint`, which is a no-op in release builds. The service layer calls `AppLogger.log` before every Supabase operation, but several repositories — including `chivo_repository.dart` for the hospital census and `referral_repository.dart` — have no logging at all. The file itself has a comment that names Sentry and Crashlytics as the planned next phase.

---

**Q2: How would you instrument the QR scan flow for distributed tracing?**

The flow is three hops: QR camera tap in `qr_scanner_screen.dart`, then `resolveQr()` in `inventory_flow_repository.dart`, then `execute()` in the same repository. I would generate a trace ID at the root (the camera tap), inject it as a custom HTTP header (`x-trace-id`) on every PostgREST call, and in Postgres set it as a session variable with `SET LOCAL app.current_trace_id = '...'` at the top of each RPC function. That gives me three named spans — `warehouse.qr_scan`, `warehouse.consultar_qr`, and `warehouse.inventario_operar` — and I can see exactly how much time each one takes.

---

**Q3: What is the saturation signal for the hospital module?**

The clearest signal is bed occupancy: the count of rows in `hospitalizaciones WHERE is_active = true` divided by the total count of rows in `camas WHERE activa = true`, filtered by branch. I would emit this as a gauge metric tagged with `sucursal_id` every minute. A secondary saturation signal is the depth of the `solicitudes_insumos` queue — the count of rows where `estado = 'pendiente'` and `created_at` is older than one hour.

---

**Q4: Why can't you use `expediente` or `hospitalizacion_id` as a Datadog tag?**

Tags must have bounded cardinality because Datadog creates one metric time-series per unique combination of tag values. `expediente` and `hospitalizacion_id` are unique per patient or per admission — if the system has ten thousand patients, those tags create ten thousand metric series, which both breaks Datadog's billing model and makes queries unusably slow. The correct place for those identifiers is in a log field or a trace attribute, where they can be searched individually rather than aggregated.

---

**Q5: How does `solicitudes_insumos` behave like a message queue?**

The table has a `estado` column that acts as delivery state: `pendiente` when the clinic creates the request, `entregado` when the warehouse fulfils it, and `rechazado` when it cannot. The clinic is the producer; the warehouse screen is the consumer. Because the row persists in the database regardless of whether the warehouse app is running, the system has at-least-once delivery semantics — the request will be there when the app restarts. Consumer lag is measurable as the count of rows in `pendiente` older than a threshold. A dead-letter queue would be a separate `solicitudes_vencidas` table or a new `estado` value like `vencido`, populated by a scheduled job for requests stuck in `pendiente` past the SLA.

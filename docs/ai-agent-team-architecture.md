# Nazar Express AI Agent Team Architecture

Status: Architecture proposal — implementation not yet deployed.
Branch: `ai/agent-team-architecture`

## Goals

Build a 13-agent OpenAI-based system for Nazar Express that can coordinate work continuously, react to business events, and assist with project completion without bypassing existing application authorization or human approvals.

## Non-negotiable safety boundaries

- Production Supabase is read-only for this architecture phase. Do not apply migrations, deploy functions, change Auth settings, or alter production data.
- Build and validate in the separate `nazar_express_staging` project first.
- No agent may directly change order payment, cancel an order, change courier assignment in a privileged way, or perform another high-impact business action without an explicit policy check and required human approval.
- Never expose Supabase service-role credentials or OpenAI API keys to Flutter clients, agent prompts, logs, or Git.
- Agent outputs are untrusted proposals. Validate structured inputs, authorize every tool call server-side, and audit consequential actions.
- Do not let agents execute arbitrary SQL, shell commands, unrestricted URLs, or arbitrary GitHub writes.

## The 13 agents

1. **NAZAR AI SUPERVISOR** — central orchestrator; routes tasks, enforces policy, tracks deadlines, handles escalation and health.
2. **Project Manager AI** — backlog, dependencies, milestone tracking, status reports and prioritization.
3. **Buyurtma AI** — order lifecycle monitoring and exception detection; cannot cancel or edit sensitive order fields without approval.
4. **Kuryer AI** — courier eligibility and assignment recommendations; final assignment follows backend authorization rules.
5. **GPS AI** — location-event processing, route and delivery exception analysis; does not fabricate location data.
6. **Xavfsizlik AI** — runtime anomaly signals and suspicious business activity detection.
7. **Mijozlar AI** — customer support drafts and request classification; personal data is minimized.
8. **Tahlil AI** — operational metrics and reports using authorized, preferably aggregated data.
9. **Developer AI** — code analysis and proposed changes in isolated branches/PRs; no direct production deploy.
10. **Tester AI** — unit, integration, regression and workflow test planning/results; cannot mark unrun tests as passed.
11. **Security Auditor AI** — RLS, grants, RPC, secrets and dependency review; reports findings and remediation proposals.
12. **DevOps AI** — CI/CD, build and deployment monitoring; deployment remains gated by environment protections and approval.
13. **Database AI** — schema/migration review and query-performance analysis; DDL only through reviewed migrations in staging.

## Runtime architecture

```text
Flutter customer/courier apps + separate Admin app
                    |
          Existing authenticated APIs
                    |
        Business events / task requests
                    v
        Supabase private task ledger
                    |
        Durable queue (pgmq, if enabled)
                    |
        NAZAR AI SUPERVISOR (Edge Function)
                    |
       policy + routing + budget checks
                    |
      OpenAI API (server-side secret only)
                    |
       allowlisted agent tools / workers
                    |
     result validation + audit + retries
                    |
      approval inbox for sensitive actions
                    |
        authorized application services
```

The supervisor is an orchestrator, not a single endlessly running process. Supabase Edge Functions are invoked by events and scheduled workers. Durable queue messages, persisted task state, leases/visibility timeouts, retries and dead-letter handling provide continuity across function invocations and restarts.

## Proposed logical data model (not a migration)

Use a private schema, not client-exposed public tables, for internal coordination. Final names and columns must be reconciled with the actual schema before implementation.

- `ai_agents`: agent identity, role, enabled state, allowed capabilities and version.
- `ai_tasks`: task type, payload reference, status, priority, idempotency key, attempts, lease and timestamps.
- `ai_task_events`: append-only lifecycle and handoff history.
- `ai_agent_runs`: model, prompt/version, token/cost metadata, duration and outcome.
- `ai_approvals`: proposed high-impact action, requester, reviewer, expiry and decision.
- `ai_audit_log`: actor, agent, action, resource reference, policy decision and trace ID.

Do not store full customer phone numbers, addresses, OTPs, delivery codes, access tokens, or other unnecessary sensitive data in prompts, task payloads, logs, or agent memory. Prefer opaque resource IDs and fetch only authorized fields at execution time.

## Task lifecycle

`queued -> claimed -> running -> succeeded | failed | retry_wait | needs_approval | dead_letter`

Every task must have:
- an idempotency key and bounded retry policy;
- a lease/visibility timeout so crashed workers can be recovered;
- maximum execution time and attempt count;
- structured output validation;
- trace/correlation ID and append-only audit events;
- per-agent and global rate/cost limits;
- explicit timeout and escalation behavior.

## Authorization and approval

- Flutter clients never call agent tools with privileged credentials.
- Edge Functions authenticate the caller or a trusted service-to-service invocation.
- A server-side capability registry allowlists each agent's tools and resource scopes.
- RLS remains the application data boundary; agents do not bypass it by receiving broad database credentials.
- High-impact actions are represented as proposals in `ai_approvals`; an authorized human approves or rejects them. Approval is revalidated at execution time and expires.
- Read-only analysis is the initial permission level. Write capabilities are added one at a time after tests.

## Model and prompt strategy

- Use OpenAI models through server-side API calls only.
- Keep model choice configurable by task complexity; do not hardcode a model assumption into the database schema.
- Version system instructions and tool schemas.
- Treat all database text, user messages, repository content and model output as untrusted input.
- Require JSON-schema/structured output validation and deterministic server-side business rules.
- Do not allow agent-to-agent prompt text to grant permissions.

## Implementation phases

1. **Discovery and schema baseline** — inspect repository structure, current staging schema, migrations, Edge Functions, existing security PRs and CI. Resolve schema gaps before adding AI tables.
2. **Minimal orchestration foundation** — private task ledger, queue, audit events, one supervisor worker and one harmless read-only test agent in staging.
3. **Reliability and controls** — retries, leases, idempotency, rate/cost limits, approval inbox and observability.
4. **Add agents in groups** — project/engineering agents first, then operational agents, then analytics/customer support.
5. **Validation** — automated tests, role-matrix tests, prompt-injection tests, failure/retry tests, cost tests and Android integration checks.
6. **Production readiness review** — separate explicit approval; no automatic promotion from staging.

## Current environment findings (2026-12-30)

- Supabase Production project `gngzbkqmgmouelsvtjqo` is active and healthy.
- Supabase Staging project `lmzadwexvlpwvgdovhmc` is active and healthy.
- Staging currently reports one migration: `20261228024124_restrict_rls_auto_enable_execute`.
- Staging currently reports no deployed Edge Functions.
- Supabase security check currently reports leaked-password protection disabled. This is a separate Auth hardening item and should be addressed through the approved staging/production change process, not by an AI agent silently.
- Existing PRs #33, #40, #47 and #48 contain open work or documented blockers. They must be reviewed before implementation overlaps or migration ordering changes.
- No AI schema, queue, agent worker, or OpenAI secret has been deployed as part of this architecture document.

## Immediate next actions

1. Inspect the complete staging schema and migration history against the Flutter/Admin app requirements.
2. Confirm available queue/cron extensions and current RLS/private-schema conventions.
3. Design a minimal staging-only migration and supervisor Edge Function.
4. Add a read-only smoke-test agent and verify task lifecycle, retry and audit behavior.
5. Expand only after staging tests pass.

This document is a design baseline, not evidence that the AI system is already running.

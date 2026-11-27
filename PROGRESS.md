# Progress

> The honest account of where goober is, kept by Claude and updated with every change.
> Started 2026-10-26, when the human said goober is now simply theirs: personal software
> they run for themselves and build products on. The human docs in `design/human/` are
> the intent. This file says how much of that intent the host in `host-src/` actually
> does, what is faked, and what comes next. Where it and the code disagree, the code
> wins and this file is wrong; please say so.

## In one paragraph

Goober today is a **single-machine host you can run your own life and products on**,
alone or with a few people. It serves a CMS (markdown, HTML, templates, listings, feeds,
attachments); runs WASM boxes behind HTTP routes, MCP tools for agents, timers, and
internal routes; gives boxes per-tenant SQLite through checked SQL and typed requests;
lets boxes call outside services with keys they never see, through an outbox that only
fires if the request commits; reads the web politely for operators, crawls, and boxes,
turning pages into text, markdown, links, schema.org data, and scraped records; signs
people in with emailed codes or OAuth (the dumb terminal, agents through the device flow,
MCP clients, or long-lived minted tokens); sends mail through Amazon SES or SMTP, boxes' mail
included; keeps agents' source code itself, building Rust in a sandbox and deploying from a
revision; and is operated by an agent over MCP with about 180 tools, and watched through a
look-only panel and a `/goober/ready` an outside monitor can graph (046). It deploys to a fresh server
with one command and backs itself up to S3: sealed nightlies kept 14 days, database
increments every 15 minutes, and attachments, any moment of which rehydrates into a
sandboxed devbox. It has had five rounds of internal review and fuzzing. Two example products run on it end to end:
an ad landing page that collects emails and surveys, and a ranch CRM and meat index fed by
the crawler. `READINESS.md` says what that means for the human's experiments. It is **not yet** the system the human docs describe: there are
no version approvals (305; approvals per connected agent are built, 035), no host write sets,
no generated code, no domain registry, and no cluster, and a few things only the human can do: run the real dumb app,
connect a real MCP client, try real AWS, and decide the open questions (Q17 to Q38).

## Status by design document

Legend: **built** (does what the doc says, perhaps narrowed), **partial** (some of it,
listed), **none** (not started), **n/a** (philosophy, or not a host feature).

| doc | status | what exists | what's missing |
| --- | --- | --- | --- |
| 000 Introduction | partial | WASM boxes with no POSIX, manifests as perimeter, fuel and timeouts, SQLite storage, ephemeral solo boxes. | Shadow traffic, A/B, forking, per-box cost. |
| 005 Goals | partial | One binary on a laptop; Caddy in front for production (setup writes a Caddyfile); identity from day one. | Mail as a channel, the bus, timers, versions with approvers, the approval queue, worst-case answers from the manifest. |
| 010 Manifest | partial | `box`, `mission`, `domains`, `behavior` (timeout-ms, fuel, memory-max-bytes), `routes.http`, `routes.mcp`, `routes.timer`, `routes.internal`, `routes.identity` (021), `templates`, `types`, `data`, `external`. Per-route exports (005 §3 supersedes signals). 5xx is the host's (011). | `signal`, mode/boundary/lifecycle beyond solo, budgets, shared isolates, `static`, `headers`, `rewrites`, 4xx clamping. |
| 012 Configs | none | | Box-less config manifests, header priority, rewrites. |
| 013 Identity | partial | Realms (per tenant, not per domain), emailed codes, cookie sessions, host operators from config, first owner, requirements in DNF with substitution, operator grant/revoke, audit. OAuth 2.1 (009): PKCE codes with consent, rotating refresh tokens with reuse detection, revocation, dynamic registration, the device flow, bearer tokens, person and agent clients, signed-in apps on the account page. Addresses proved before an account stays (invites expire in 30 days), and sign-in events boxes hear (021). | Passwords, passkeys, box `grantable`/`revocable`, realms per primary domain, the operator dive handshake, a separate origin for the screens (Q24). Rate limits, new-grant email, and browser sessions on the account page are built (013 review). |
| 015 Domains | partial | Domains live in the host config (005 §6): a tenant's, or a redirect the host answers with a 301 to its primary, keeping the path. | The registry table, one primary per tenant enforced, verification, TLS ask hook. |
| 018 Reserved | partial | `{!tenant}`, `{!user_id}` in requirements; `{!email}`, `{!user_id}`, `{!tenant}`, `{!domain}` in `require`; `client_id` for agents and a `caller` block for internal calls in the request document; `!` names refused. | Substituting `!client_id` and the rest in requirements; one-setter enforcement across protocols. |
| 019 Conflicts | partial | Overlapping routes refused at upload; across boxes a literal beats a parameter; `route_check` names what answers a path and what it shadows. | Traffic decisions, given-up routes, static and rewrite conflicts. |
| 020 DataFlow | partial | `data.sqlite3.$strategy` with `pattern: "sql"`, `{!tenant}` database names, a fixed `tenant` per strategy so one database spans domains, and boxes sharing databases with their own grants, their schemas checked to fit (008 §4). | `by_id`, `by_index`, named writes, generated row structs, data signatures. |
| 021 PrimaryKeys | partial | One id service (038): ranges vended durably, users, invites, uploads, and keys of type `id` stamped by the host and refused when a box names one; ids as strings; restores jump past. | Other host tables' ids; per-thread slices; a cluster's counter. |
| 023 Sourcing | none | | Sources, `append`, event routes, cursors. |
| 025 DataShape | none | A SQLite transaction per database per request (008 §6). | Write sets, bundles, layered reads, leases, worst-case checks. |
| 028 Query | partial | Direct SQL under SQLite's authorizer, row limits, step budgets; grants are a box's whole reach, and `grant_usage` shows what each is used for (008 § 4.1). | `pattern: "query"` iterators, plan checks, pagination cursors. |
| 030 Larger env. | partial | `external` services by verb and path, `require` pins from the context, credentials by key name, per-request budgets, never past the request's deadline, an egress log (015); box-to-box calls (016); the web as a service through the host's robot (017). | OpenAPI documents and generated clients, async calls, per-service rate limits. |
| 035 Outbox | partial | Elements committed with the request's writes, a dispatcher delivering each service from its own oldest element (one stuck service never blocks another), backoff, stable idempotency keys, dead letters and retry, and stranded outboxes found by scanning storage (015). | Result routes, delivery to internal routes. |
| 036 Json | partial | The types document in the strict subset (plus `date-time` and `date`), stored with the version, used to check bodies, queries, tool inputs, and typed responses; int64 as strings; defaults filled (011). | `token`, change classification, generated structures and serializers. |
| 037 Http | partial | Typed path params, verbs, cross-site POST refusal, ETags on content and box GETs; declared `body`, `max-body-bytes`, `query`, `request-headers`, and typed `response`; the status vocabulary; CORS per route (011). | ETags that skip the box, compression, ranges, declared redirect targets; undeclared routes still see every header and parameter. |
| 038 Mail | partial | Mail in through Stalwart and `routes.mail`, with reply tokens and the box's answer as the SMTP answer (024). Mail out through SMTP or Amazon SES; boxes send through a host `mail` service, via the outbox, within per-tenant and per-address daily limits; a sandbox sends nothing (018). | Senders verified by SPF or DMARC alone (only a DKIM signature aligned with From names an account, 024 § 5), verified senders per domain for mail out, `send-email@1`, bounce handling. |
| 039 Internal | partial | Internal routes with callers, synchronous calls carrying the person and tenant, both sides checked, cycles refused, depth capped, deadlines shrink (016). | Outbox to boxes, idempotent routes, typed generated calls, tenant binding by path, worst-case sums. |
| 040 Bus | partial | In-process (036): `publish` on strategies, moved on commit; `routes.sse` subscriptions evaluated read-only, coalesced, shared per signature, refreshed, over SSE with keepalive and a 15-minute life; `bus_status`. | A cluster (NATS), publishing from operator SQL, topics from route parameters. |
| 041 Reserved routes | built | The reserved prefixes are refused, plus `/error-message/` and `/attachment/`. | `/internal/` hooks have nothing behind them yet; reserved mail addresses. |
| 045 Time | partial | Timer routes (every-ms, cron), `by_timer` sources with per-row zones and one-shot at-fields, 045's DST rules, catch-up, operator tools (014). | Spreading fires, `target` to internal routes, `tenant-field`, typed row structs, pause and resume. |
| 050 Agents/MCP | partial | The operator MCP endpoint. Agent tokens (009), refused on HTTP routes unless `"agents": true`. `/mcp` on every domain with box tools, typed inputs, filtered discovery, an audit log, and RFC 9728 metadata (012). | Resources, subscriptions, sessions and cancellation, per-agent quotas, a run with a real MCP client. |
| 060 Files | partial | Attachments: sniffed types, a ledger, bytes through the WAL, an upload path (007 §7). | The `upload` verb on box routes, resizing and metadata stripping, `asset` responses, the sweeper. |
| 064 Keys | partial | `keys/system/...` and `keys/tenant/{!tenant}/...`, set write-only by operators, each bound to the hosts it may be sent to, attached by the host at call time (015); the host's own AWS and backup keys can be set only on the machine (018, 019). | The vault, envelope encryption, rotation, user keys, the key screen for people. |
| 070 UI | partial | Markdown, Mustache with layouts, content negotiation for box JSON through templates, strict CSP on templated pages (007). | `static` in manifests, pins, the `/goober/` client script, sign-in through the product layout. |
| 099 The system | partial | Plain HTTP behind Caddy, on loopback only (043); systemd units from setup; Stalwart for mail in (024), Amazon SES for mail out (018); backups to S3 in place of Litestream (019). The whole stack is 046 § 1. | NATS, Caddy's on-demand TLS ask (certificates come from the Caddyfile's site lines), Stalwart for mail out. |
| 110 Languages | none | Boxes are written by hand in WAT or Rust against the JSON ABI. | C and Rust generators. |
| 120 Boundary | partial | Bounds-checked pointers, host-copied results; a JSON request document (005 §3). | Struct layouts, pickup and relocation, arenas. |
| 150 Deep manifest | partial | The fields above. Unknown fields refused, unbuilt known ones warned. A route's `limits` (fuel, rate, concurrent, body-max-bytes), which 150 lacks (047 § 13). | Most fields; deploy-time defaults and hash-named versions. |
| 300 Operating panel | partial | Access log, box logs, `host_health`, `access_log` and `box_logs` tools. The panel (028): its own origin (`operations.domain` or `operations.listen`), host-role sign-in, look-only; traffic rollups from the access, egress, and mail logs (five-minute buckets, 7 days, within `limits.traffic-bytes`: 045), errors, box failures, external services, log volume and uploads, key graphs, `/goober/ready`'s `health` for an outside monitor (with Prometheus text), the heat map, data-flow graphs, the change log from the WAL, operator actions, a read-only database explorer, and per-domain controls with their reports, which a person may change from the panel at any time (047; past 300's "tune within those bounds": 046 § 11); `host:observer` read-only over MCP too. Heat studies (048): a domain's heat, weight, rates, and concurrency by endpoint over a chosen window (the host's own paths left out), with suggested controls, and the Studies view. | Version approvals, tuning instances and queues, counters, traces, cost, memory, a box's request queue depth, client classes in the access log (a study classifies its own), `principal_kind`, alerts. |
| 305 Approvals | none | Dev policy: an upload that passes the checker goes live (005 §9). | The registry by hash, diffs, policies, modes. |
| 310 Deployments | partial | Versions kept; promote rolls back. | Shadowing, comparison reports, splitting. |
| 315 Static bundles | none | Content is written straight to disk. | Bundles, rogue-content checks. |
| 320 Working set | none | | Drafts for editors and agents. |
| 325 Managing keys | none | | |
| 330 Stability | none | | Capabilities, providers, pins, replay. |
| 390 Quotas | none | Not quotas, but beside them: per-domain controls (047) are operator-set rate, concurrency, body, timeout, fuel, and closed limits per domain, API, box route (its manifest's `limits`), and endpoint, with refusals clear and counted. | Users, rows, bytes, and uploads per tenant; red lines; requests per day. |
| 400 Cluster | none | Single machine only. | |
| 410 API | partial | About 180 MCP tools: versions, content, pages, templates, attachments, schemas, databases, identity and clients (and minted agent tokens), timers, keys, the outbox, the web and crawls, backups, source projects, the Rust binding, and the site and box guides. | HTTP twins under `/goober-operations/`, host roles below owner, most catalog entries. |
| 420 Migration | mostly | `follows` steps classified by kind; expansions, emulated type changes, and indexing in place; contractions as tombstones after a person's approval; upgrade boxes with rows handlers, dry run on copies, snapshot first (041). | `writes` and `reads` handlers (no named writes yet), so a forced upgrade waits for older boxes to go; emulated reads aren't converted for older boxes; tombstoned columns aren't removed. |
| 521 Source | built | Drafted by Claude at the human's request, uncommitted for the human. Projects with numbered revisions, content stored once, commits that land on top when they don't overlap, diffs, revert; builds of Rust (in a bubblewrap sandbox, offline, vendored crates), WAT, or prebuilt WASM; deploys of schemas, boxes, and sites; eleven MCP tools and `goober.py source` (020). | Branches, merges inside a file, GitHub mirroring, deleting projects, crates beyond the vendored set. |
| 663 Backups | built | Drafted by Claude at the human's request, uncommitted for the human. Sealed (ChaCha20 + HMAC) nightlies kept keep-days by timestamp, page-level database increments, attachments queued once each, rotation, `backup_status`, and `goober-host rehydrate` into a sandboxed devbox (019). | Restore points in the panel (its Logs and uploads view shows uploads per day and what the bucket holds), multipart uploads past 5 GiB, two destinations, key rotation, restoring into a live host. |
| 800 Crawl | partial | Drafted by Claude at the human's request, uncommitted for the human (Q32). The robot: robots.txt, pacing per site, public addresses only (pinned through redirects), a cache with conditional refetches, opt-out; views (html, text, markdown, links, meta with the shop platform, JSON-LD, tables, select, extract); operator crawls with scope, sitemaps, and records; a `web` service for boxes; the ranches example (017). | JavaScript rendering, a public opt-out page, sharing crawl results between boxes, robots and pacing state across restarts. |
| 999 Mobile | partial | OAuth as a person client (009); the `terminal` and `desk` boxes (010): me, config, sync, dashboards, idempotent decisions, devices, events; approvals, alarms, dashboards, and settings from agents over HTTP or ten MCP tools, typed by the host, with no write path to decisions; a 6am briefing timer in each device's zone (014); ETags on the snapshot; 57 end-to-end checks. Local mode answers the emulator's 10.0.2.2. | Push (decision 7), telling an agent's box about a decision (agents poll), a run with the real app. |

## Production readiness, honestly

Fine for **one person on a laptop**, and for a **personal VPS behind Caddy**
(`just deploy you@server [--without-rust]`: Ubuntu 24.04+ or Debian 13+, a `goober` user,
systemd, bubblewrap, local nightly copies, and S3 backups when setup is given a bucket;
written and dry-run here, not yet run against a real server), with these caveats:

- **Mail** goes through SES (`identity.mailer: "ses"`) or SMTP; otherwise the dev mailer
  writes `.eml` files and nobody else can sign in. SES and S3 are tested against stand-ins
  that check AWS signatures, and the signer against AWS's published examples and curl, but
  not yet against real AWS. A new SES account starts in its sandbox.
- **Rate limits** are per client address and in memory: they reset on restart, and a
  client with many addresses gets many budgets.
- **Secrets sit in files** protected only by mode 0600: the operator token in the config,
  the SMTP password in its own file. There is no vault (064).
- **Backups go to S3** when `backup.s3` is set: sealed with a backup key that must also be
  kept off the machine (`goober-host backup key`), or nothing can be restored. Rehydrate is
  tested end to end against a stand-in S3. Without a bucket, backups are local copies only:
  one of storage each night in `backups/`, the newest 14 kept on the same disk (3 once S3
  backups are on), counted as `local-copies` in the `limits` check, with no byte budget
  (045 § 6).
- **Nobody is told** when something is wrong: nothing alerts. Point an outside monitor at
  `/goober/ready` (HUMAN.md § 1; 044 § 4.1 is the open decision).
- **Logs rotate** daily or at 256 MiB, stay 7 days on the machine, and are archived sealed
  for 400 days (032); the access log still records paths, which can
  hold user data (300 wants none).
- **No version approvals**: whoever holds an operator token ships code live (005 §9), unless
  a person has turned approvals on for that agent in the panel (035).
- **Box isolation is wasmtime's** (fuel, epoch deadlines, one memory and one bounded table,
  no imports beyond `goober`). The host around it has had one internal review, fuzzing,
  and a sanitizer run (`013.SecurityReview.md`), and no outside review. The identity screens
  still share an origin with box pages (Q24).
- **Keys** for outside services are plain 0600 files, write-only through the tools, and
  each goes only to the hosts it was set for.
- **Source builds** run cargo and build scripts from vendored crates inside bubblewrap (no
  network, no secrets); bubblewrap on Ubuntu 24.04's AppArmor rules is untested.
- **Minted agent tokens** live up to a year (Q31): treat one like a password, and revoke it
  from the account page when an agent is done.
- **The robot** reads only public addresses, obeys robots.txt, and paces itself, but what a
  product republishes from other sites is the human's call (Q33).

## The plan

Ordered by what makes goober the human's own daily software first, then what makes it
safe to build products on. Checked items are done, tested, committed, and pushed.

### Phase 0: ingest 999 and tell the truth
- [x] Index `999.Mobile.md` in CLAUDE.md and README; fix the README's stale "no code yet".
- [x] Write this file.

### Phase 1: the mobile terminal (999)
Decisions taken provisionally from 999's own recommendations, recorded in
`design/machine/009.OAuth.md` and `010.Terminal.md`, each reversible:
1 clients say what they are, 2 loopback any port, 3 standard discovery and the fixed
client_id `dumb-terminal`, 4 `/terminal/v1/me`, 5 `minutes`, 6 product approvals only.
Decision 7 (push credentials) waits for the human; the terminal works by hourly pull.
- [x] OAuth in the identity package: clients with `acts_as`, authorization codes with
      PKCE S256, rotating refresh tokens with reuse detection, revocation, grants.
- [x] Host endpoints: `/.well-known/oauth-authorization-server`, `/oauth/authorize`
      (sign-in, then a consent screen that shows where the client comes from),
      `/oauth/token`, `/oauth/revoke`.
- [x] Bearer access tokens on box routes and pages, resolved into the same caller as a
      cookie session; 401 with `WWW-Authenticate` and JSON for API callers.
- [x] Agent tokens refused on HTTP routes unless the route says `"agents": true` (050).
- [x] Clients from the host config (`identity.clients`), and operator tools
      `client_list`, `client_put`, `client_remove`.
- [x] Dynamic registration and the device flow (`/oauth/register`, `/oauth/device`,
      `/oauth/device/verify`), agents only. See `design/machine/009.OAuth.md`.
- [x] The account page lists signed-in apps and agents, with revoke.
- [x] The `terminal` box: me, config, sync, dashboards, decisions (idempotent by key,
      409 on a different key), devices, events.
- [x] The `desk` box for agents: create approvals, read their outcome, set alarms and
      dashboards; no write path to an approval's status.
- [x] An end-to-end script that plays the app against a running host (`just terminal-e2e`,
      now 57 checks with MCP and the briefing). See `design/machine/010.Terminal.md`.
- [ ] Try the real dumb app against the demo host. This needs the human: sign-in happens in a
      real browser. The app's own e2e test is tied to its dev server's `/oauth/consent`
      shortcut, so it can't drive goober's consent screen unchanged.

### Phase 2: agents as first-class callers (050), and the types they need (036, 037)
- [x] The `types` package: a box's OpenAPI types document in 036's strict subset, stored
      with the version, checked at upload (`design/machine/011.Types.md`).
- [x] Routes declare `body`, `max-body-bytes`, `query`, `request-headers`, and `response`;
      the host checks requests before the box wakes and typed responses before they leave.
- [x] `/mcp` on every domain for bearer tokens, serving box `routes.mcp` tools, discovery
      filtered by the person's roles, inputs typed, every call audited in `logs/agents.log`;
      RFC 9728 protected-resource metadata so MCP clients find the realm
      (`design/machine/012.Agents.md`).
- [x] The desk box offers ten MCP tools and typed HTTP bodies; the end-to-end script asks
      over MCP and answers on the terminal (55 checks).
- [x] The account page shows what the person's agents did (the newest 20 tool calls).
- [ ] Connect a real MCP client (Claude Code or Grok) to `/mcp` through OAuth.

### Phase 3: production readiness
- [x] A real mailer: SMTP with TLS through curl, from a background queue so timing reveals
      nothing, the password read from a file and kept off the command line; setup asks.
- [x] Rate limits per client address: one budget for everything (`limits.requests-per-minute`)
      and tighter ones for sign-in, tokens, registration, the device flow, consent, uploads,
      and `/mcp`; `listen.behind-proxy` reads the address from X-Forwarded-For behind Caddy.
- [x] Online backups (`just backup DEST`, SQLite's backup API, safe while running) and a
      tested restore into empty storage (`just restore FROM`). Litestream is still to come.
- [x] Logs rotate at 64 MiB keeping three; the access log records paths (capped), never
      query strings or tokens. (Paths themselves can still hold user data.)
- [x] JSON error bodies for API callers; HSTS on TLS; strict Host headers; the templated
      CSP on box pages; no CR/LF in any header; a private umask for everything stored.
- [x] Graceful shutdown: stop accepting, finish in-flight requests (up to 10 s), then close;
      `/goober/health` for Caddy, which setup's Caddyfile now checks.

### Phase 4: security review
- [x] Three read-only reviews (identity and OAuth; content and files; the box boundary,
      SQL, operators, and HTTP), every confirmed finding fixed with a test or recorded with
      a reason: `design/machine/013.SecurityReview.md`. Two findings let one box crash the
      whole host; both are fixed.
- [ ] A separate origin for the identity and consent screens (Q24), the one finding whose
      full fix is a trust-boundary decision for the human.
- [x] Fuzz the parsers and property-test the SQL authorizer (`just fuzz`, under ASan and
      UBSan): every parser clean; two authorizer holes found and fixed (013 F1, F2).
- [x] Fuzz the multipart parser and the HTTP server (raw mutated requests over sockets; the
      server stays up and answers afterwards). Multipart boundaries are capped at 70 characters.
- [x] A second review (2026-10-27): correctness of the network, outbox, scheduler, keys, mail,
      and shutdown code, and product readiness; twelve correctness findings and three deploy
      blockers fixed (013 R1 to R12, P1 to P3), among them a `..` path value walking out of
      an external call's declared path with its credential attached.
- [x] A third review, of the robot and the example products: eleven findings fixed (013 W1 to
      W11), among them a robots.txt that could hold a thread for 23 s and a cache a box could
      read past its own allow list. The whole suite also passes under ASan and UBSan.
- [x] A fourth review (2026-10-27, evening), security and code quality across the host: every
      finding fixed or recorded (013 S4-1 to S4-12, Q4-1 to Q4-14), among them nested
      templates that could crash the host, a box sending a stored key to its own server,
      services reaching private addresses, timers firing another box's rows, and a
      multi-database commit that could enqueue mail for writes that didn't land.
- [x] A fifth review (2026-10-28), of the backup, source, and mail code: twelve findings fixed
      (013 V1 to V12), the worst a build script that could make the host read a key file and
      echo it into a job log. The suite (260 tests) passes under ASan and UBSan.

### Phase 5: the rest of the HTTP contract (037)
- [x] ETags and 304 on box GETs (from the answer's bytes; the box still runs).
- [x] The status vocabulary: 5xx is the host's, redirects only to same-site paths, `empty` is 204.
- [x] CORS per route (`"cors"`), preflights answered by the host, never with credentials.
- [ ] ETags from commit versions, so a 304 doesn't wake the box; compression and ranges.

### Phase 6: time (045)
- [x] Timer routes with `every-ms` and `cron`, and data-driven `by_timer` sources firing per
      row in each row's zone or once at a row's `at-field` (turned off with the fire's own
      writes); catch-up after downtime; `timers_list` and `timer_run`
      (`design/machine/014.Time.md`).
- [x] The desk's 6am briefing: in each device's zone, "N approvals are waiting for you."

### Phase 7: effects (030, 035, 039) and push
- [x] External services (`external`, `goober_call`): safe calls now, effectful ones through an
      outbox committed with the request's writes, delivered in order with retries, one
      idempotency key, dead letters, and operator tools; a write-only key store
      (`design/machine/015.Network.md`).
- [x] Internal routes (039): `routes.internal` with callers, called synchronously through
      `goober_call` as the same person, both sides checked and cycles refused at upload
      (`design/machine/016.Internal.md`).
- [ ] Outbox elements addressed to a box, idempotent internal routes, and timer targets.
- [x] Outbox result routes (035), so a box hears how its delivery went: `result-route` on a
      method, `routes.result`, and `delivery.timeout-ms` up to two minutes for model APIs.
- [ ] Push through FCM once decision 7 is made (Q26).

### Building products
- [x] `box_guide` on the operator MCP: the boundary, manifest, routes, tools, timers, data,
      and types in one read, so an agent can build and deploy a product from it.
- [x] Landing pages and forms: plain HTML forms arrive decoded as `form`, every request has
      a pseudonymous `client_key`, anonymous writes have their own budget, and static site
      generator output (`_astro/`, `_next/`) is served.
- [x] Agents that can't do OAuth: `agent_token_mint` (Q31); `rust_binding` hands a remote
      agent the Rust binding; operators may push 64 MiB bodies once their token checks out.
- [x] Boxes share databases, across domains with a fixed `tenant` (008 §4, Q29, Q30).
- [x] The `leads` example: an ad's landing page collecting emails, consent, surveys, and UTM
      tags; optional confirmation mail through the outbox; tools to count, tally, and export.
- [x] The `ranches` example: a ranch CRM with an outreach log and a meat index read by the
      robot; public `/meat/offerings`. `just products-e2e` plays both as GrokBot (30 checks).
- [ ] Run a real experiment: a real domain, a real mail provider, a real ad, and Grok
      connected over its remote MCP tool. This needs the human.

### Phase 8: deploying (099)
- [x] A `server` build preset: one binary, libstdc++ linked in, needing only glibc 2.38.
- [x] `just deploy you@server`: build here, install there (Caddy, a `goober` user, setup,
      systemd, nightly backups), and upgrade on later runs. Caddy's health check works on
      any Host. Dry-run here; not yet run against a real server.
- [ ] Run it against the human's new machine.

### Phase 9: the robot (800)
- [x] The `web` package: URLs, robots.txt, a tolerant HTML parser, and the views, fuzzed.
- [x] The robot in the host, operator `web_fetch` and crawls, and the `web` service for boxes
      (`design/machine/017.Crawl.md`).
- [ ] Robots and pacing state that survives a restart; a public opt-out page (Q32).

### Phase 10: mail and backups (018, 663)
- [x] The `aws` package: SigV4 (AWS's examples and curl agree), S3, and SES.
- [x] SES as the host's mailer; a `mail` service for boxes through the outbox, with limits;
      the `sandbox` flag (`design/machine/018.Mail.md`).
- [x] Backups to S3: sealed nightlies with rotation, page-level increments, queued
      attachments; `goober-host rehydrate` and `just rehydrate`; `just backup-e2e`
      (`design/machine/019.Backups.md`).
- [ ] Run against real AWS: a verified SES domain out of the sandbox, a bucket, and a
      rehydrate on the human's laptop. This needs the human.

### Phase 11: source kept in the host (521)
- [x] The `source` package and the operator tools: create, checkout, commit, log, diff,
      revert, build, deploy, jobs (`design/machine/020.Source.md`).
- [x] Sandboxed Rust builds (bubblewrap, offline, vendored crates), WAT, and prebuilt WASM;
      Rust on every deploy (`--without-rust` to skip); `goober.py source` for people.
- [x] Deploys install a C toolchain for crates' build scripts, and end by checking everything:
      services, timers, `goober-host toolchain` (a real sandboxed Rust build with a derive),
      Stalwart on port 25 refusing an unserved address, and the mail hook; a failed check fails
      the deploy.
- [ ] Grok driving the loop over its remote MCP tool. This needs the human.

### Phase 12: identity events and mail templates (013, 038)
- [x] Accounts exist once an address is proved; invites never taken up expire in 30 days;
      sign-ins append `first-verified` and `signed-in` events; boxes hear them through
      `routes.identity`, after commit, in order, with retries (`design/machine/021.IdentityEvents.md`).
- [x] A site's `/mcp` with no tools for the caller says where the operator endpoint is.
- [x] Mail templates for every mail, with defaults (a welcome for new addresses, a leaner one
      for returning), per-tenant and host-wide overrides, a layout, HTML with a text part,
      operator tools, and boxes sending their site's own templates (`design/machine/022.MailTemplates.md`).
- [x] Operator OAuth: `/oauth/operator`, an issuer in the host realm that only operators sign
      in to, advertised by `/goober-operations-mcp`'s 401, so agents whose connectors only
      speak OAuth (Grok) reach the operator tools (`design/machine/023.OperatorOAuth.md`).
- [ ] Grok connecting through it for real. This needs the human.

### Phase 13: mail in (038)
- [x] `routes.mail.$address.receive` (exact, local@ on every domain, catch-all `*@`, params,
      `{name : token}`), one box per address per domain; the MTA hook at
      `/internal/routes/mta/stalwart` (loopback, no proxy headers, a bearer token from
      `mail.inbound.token-file`); RCPT refused at the door, one recipient per message; DATA
      parsed (MIME, charsets, attachments kept in the host), automatic mail dropped unless a
      route opts in, the box's answer as the SMTP answer (250, 550, 451); signed reply
      addresses minted by `send` with `reply`; attachments read by handle.
- [x] Stalwart 1.0.1 (pinned, checksummed) installed or upgraded and configured by every deploy
      (`--without-mail` skips), never able to relay or queue, with Caddy's certificate and the
      MX records printed (`tools/stalwart.sh`); `just stalwart-e2e` and `just mail-e2e` run the
      real Stalwart, the second against a real host and box, over SMTP.
- [ ] Verified senders (038 § The sender is a verified claim): Stalwart's hook carries no SPF,
      DKIM, or DMARC result, so `sender` is null (Q39).
- [ ] Mail reaching the real server: port 25 open, MX records, a first message. This needs the human.

### Phase 14: telephony (designed, waiting on the human)
Proposed in `design/machine/025.Telephony.md`: a number per tenant from a rented provider,
`routes.phone` for texts and calls in, a `phone` service for texts out, host-config grants
that upload checks, `host:owner`-only spending, STOP/HELP and opt-outs in the host, and a
spend cap. Nothing is built until Q42 to Q49 are answered.
- [ ] The human ratifies 025 and picks a provider (Q42) and a first path (Q43).

### Phase 15: the email worker (026)
- [x] Outreach mail: a service's own `from`, threading headers, one-click unsubscribe and a
      per-tenant list (018 § 3).
- [x] Result routes and two-minute deliveries, for model calls (015 § 3).
- [x] Replies in a thread the person started get their own daily allowance.
- [x] Host-built JSON-LD for box templates (007 § 8).
- [ ] M1: Stalwart's DMARC strict, once real mail arrives (Q39).
- [ ] M2: SES bounces and complaints through SNS, unsubscribing hard bounces and complaints.
- [x] M3: `mail_activity`, a tenant's mail in and out for operators and agents.
- [x] M4: attachments on `send` (783).
- [x] M5: per-tenant daily caps on outbox calls per service (`limits.outbox-daily-per-service`).
- [x] M6: markdown in `send` (783).

### Phase 16: shared partials (027)
- [x] `_partials/$name.html` included by `<!--#include name-->` in pages, box templates, and box
      HTML with `"includes": true`; active links by `data-match`, `data-match-exact`, and
      `nav-key`; `@auth` variants; ETags after expansion; `partial_put`, `partial_get`,
      `partial_list`, `partial_delete`, and `route_check`'s `partials`.

### Phase 16b: trying content without writing it (007)
- [x] `page_render` previews unsaved pages, templates, partials, and files, and a listing's
      feed; `template_get` reads any template, built-ins too; a page's `json_ld` field; Atom
      author and categories; `content_put` sha256; csv, atom, webmanifest, and other types.

### Phase 16c: deploys that can't leave the site down
- [x] `/goober/ready`: build, uptime, and each subsystem (storage, identity, boxes, mcp,
      queue, change log, traffic), 503 unless all are fine; `host_health` lists each box's version.
- [x] The panel's stores never stop the host from starting; it serves without them and says so.
- [x] The server keeps the previous build; a new one not ready within a minute is rolled
      back, with its log printed. `tools/readiness.py` then checks from outside (pages,
      discovery, MCP, boxes), with per-site lists in `~/.config/goober/readiness.d/` on the deploying machine
      (`tools/readiness.d/` holds a template).
- [x] The server runs readiness.py on itself after each deploy and publishes it at
      `/goober/deploy` (and `deploy` in `/goober/ready`), for bots' post-deploy checks.
- [x] Caddy holds requests through a restart (`lb_try_duration 15s`) and answers a retryable
      JSON 503 with Retry-After when the host is down; the deploy adds both to an existing
      goober Caddyfile after `caddy validate`.
- [ ] The root cause of the 2026-10-29 outage, from the server's log (the human's step).

### Phase 17: the operator panel (028)
- [x] The panel on `operations.domain` (never a tenant's) or `operations.listen`, signed in as a
      host identity with `host:owner`, `host:operator`, or `host:observer`; look-only.
- [x] Traffic rollups derived from the access and egress logs (`operations` package): a
      tailer with a cursor, rotation-safe, backfilled from the logs on first start.
- [x] The change log from the host WAL's observer, and operator actions linked to their changes.
- [x] Tools `traffic`, `hot_boxes`, `box_graph`, `changes`, `change_get`, `operator_actions`; the
      read-tool set, which is all `host:observer` may call over MCP.
- [x] Views: overview, traffic, data flow, boxes, one box, change log with diffs, database.
- [ ] On example.com: an `A` record and Caddy line for `ops.example.com`, and
      `operations.domain` in host.json (the human's step).
- [ ] Approvals (305), tuning, counters, traces, and cost.

### Phase 18: progressive web apps (782)
- [x] Apps over a scope (the whole domain or a part), the generated manifest, worker
      (offline, push), and register.js under /goober/pwa/$app/, and `<!--#include pwa-->` in
      the built-in base template.
- [x] Web Push: VAPID and aes128gcm (`webpush`, on static OpenSSL 3.5.1), subscriptions with
      topics, a box `push` service through the outbox, gone subscriptions dropped.
- [x] Tools `pwa_put`, `pwa_get`, `pwa_list`, `pwa_delete`, `pwa_subscriptions`, `push_send`.
- [x] Checked in headless Chromium: the worker controls the scope, no installability errors,
      offline pages and the fallback.
- [ ] A real push end to end on a phone (the human's step), and a panel view of apps.

### Phase 19: a community that meets by mail (783)
- [x] `"markdown"` on `send` (M6); `"attachments"` on `send` (M4); `"invite"` on `send`:
      RFC 5545/5546 invites (the `calendar` package); RSVPs read back as `calendar`.
- [x] `reply_text` on received mail: the person's own words, without the quoted digest.
- [x] The recipe in `box_guide` and 783.
- [ ] Bounces and complaints reaching the box (M2); the community box itself (Grok builds it).

### Phase 20: host libraries (831)
- [x] `"libraries"` in manifests, checked at upload; `goober_lib` in the ABI and the Rust binding;
      `library_list` and `library_get`; calls and tzdata on the access line.
- [x] `time@1`: now, parse, format, to_utc, add, diff, start_of, zone, zones, recur.
- [x] `ics@1`: parse, build, invite, respond (REPLY or COUNTER), interpret, counter_accept,
      counter_decline, expand; the `calendar` package (RFC 5545 model, RRULE, VTIMEZONE, zones).
- [x] Mail speaks ics@1: invites, `"ics"` on send, `calendar` on received mail.
- [ ] Writing VTIMEZONEs; VTODO helpers; free/busy; a `locale@1`.

### Phase 21: operator scope (030)
- [x] Each operator (a person, a token, the config's token) acts on all tenants or a set, kept in
      `storage/operations/scopes.json`; every operator tool has a scope rule, deny by default.
- [x] Changed only in the panel's Operators view (an owner sets anyone's; an operator narrows
      their own); `operator_scope` tells an agent where it stands; `token create --tenants`.
- [x] The panel narrows itself for a focused person.

### Phase 22: invites, consent, and mail preferences (029)
- [x] Invites in the realm: the record, the host's `invite` template with links no template can
      drop, accepting by code (roles, terms, lists), declining as a block, one reminder, lapse
      and cooling; `invite_*` tools; a box's `invites` service with roles the config allows.
- [x] Mail categories (reply, transactional, confirm, outreach, list) checked at the call and
      at delivery; the host's footer with the postal address; `List-Id`.
- [x] Lists with double opt-in (`subscribe`, `/goober/list/`), the preferences page, the
      account page's Mail section, and `consent.db` with a five-year log.
- [x] Blocks lifted only by the person (signed in, with a statement) or in the panel.
- [x] `tenants` in the host config: postal address, terms, privacy, invite roles and limits.
- [ ] SES bounces and complaints as blocks (026 § 6); a host-wide block; data subject requests.
      (CASL's one-message referral rule isn't planned: the human chose US law, 2026-10-30.)

### Phase 23: the content kit (031)
- [x] /sitemap.xml and /llms.txt from pages' front matter, a sitemap index for boxes' sitemaps.
- [x] Posts: a built-in post template, BlogPosting JSON-LD, canonical, OG/Twitter, rel
      prev/next, list-template, authors in feeds.
- [x] content_deploy (sha and etag before, signed-out checks after), list_etags, url_check,
      page_lint; etags on page_get and if_etag on page_put.
- [x] Compact page_render, build logs, and diffs (verbose for the rest); aliases,
      ignored_arguments, schema hashes, tool_schemas; the tenant filled in when only one fits.
- [x] Box pages in the site's layout (front matter `layout: base` in a box template, now
      documented and tested); box_render previews; version_upload dry_run; noindex in base.
- [ ] Pinned partials and parameters (031 § 7); an approvals ledger (031 § 7): waiting on the human.

### Phase 24: logs, performance, and auditing agents (032)
- [x] The `logs` package: an envelope (at, log, seq, host), a hash chain through every line and
      across rotations and processes, daily and size rotation with manifests, verify, search.
- [x] Every host log through it, addresses as keyed hashes; an `audit` log of operator tool
      calls, auth failures, sign-ins, panel writes, reloads, start and stop, and CLI tokens.
- [x] Rotated logs uploaded sealed with their manifests, kept 400 days; 7 days on the machine.
- [x] Live per-URI statistics and flow in memory; `uri_stats`, `uri_tree`, `uri_flow`,
      `agent_audit`, `log_search`, `log_verify`, `log_status`.
- [x] Panel views: Sitemap (an icicle of the site), Performance, Agents, Content, Logs.
- [ ] Alerting a person when a flag goes up; S3 object lock (set outside goober).

### Phase 25: speaking HTTP to any API (033, 034)
- [x] The research (033): description formats, an audit of popular APIs, the gaps.
- [x] `vault` (sealed values bound to tenant, service, and owner), `specs` (pinned OpenAPI
      2.0 to 3.2 with operations by id or `VERB /path`), `signing` (OAuth 1.0a, checked against
      X's published example).
- [x] Manifests: `spec`, `op`, auth kinds (header, bearer, basic, query, oauth1), `credentials:
      "sealed"`, `connect` (paste, oauth2 with PKCE), constant headers, json/form/multipart/raw
      bodies, chunked uploads, polling, `error-when`, `limits`, `any-public`.
- [x] Host-run connections at /goober/connect/ with single-flight refresh and remembered
      generations; spec_put/list/get; specs in source projects; `goober-host vault key`.
- [ ] Pagination, resumable and presigned-POST uploads, GraphQL methods, JWT and template HMAC
      signers, Overlays, Bluesky OAuth, inbound webhook verification; OAuth 1.0a's three-legged flow.

### Phase 26: approvals per connected agent (035)
- [x] A switch per agent (OAuth agent, token, or the config's token), off by default, flipped
      in the panel's Operators view by an owner (or an operator for their own agents).
- [x] Changing calls held as requests; read tools and `approval_status` never wait; approve
      runs the call as the agent, deny never runs it; requests expire in a day; audited.
- [ ] Standing rules per tool or tenant, 305's version registry and modes, notifications.

### Phase 27: the bus (040, 036)
- [x] `bus` package; open HTTP streams; `publish` and `routes.sse` in manifests.
- [x] Publish on commit; read-only, coalesced, shared evaluations; Last-Event-ID; limits;
      keepalive; `bus_status`; tests end to end.
- [ ] NATS for a cluster; a JavaScript helper in the asset kit.

### Phase 28: the deploy as an operations audit (028 § 8)
- [x] `goober-host audit`: the panel, Caddy's sites, the mailer, backups, operators;
      `audit.quiet` in host.json; tests.
- [x] Every deploy runs it and offers to set up the panel at `ops.` once its DNS is ready
      (or never to ask again), checked and put back if refused.
- [x] Missing settings asked for at deploy: the postal address per tenant, the SES from
      address, the backup bucket, the AWS keys, an operator; applied, checked, put back.
- [x] Redirect domains (`{"redirect-to": ...}` in `domains`, a 301 or 308 from the host); the
      audit suggests `www.` for a site, and the deploy offers it (yes, not now, never) and adds
      it to Caddy's site line, checked and put back if refused; tests.
- [x] `just deploy ... --add-tenant [DOMAIN]`: a wizard for one new site (domain, tenant, owner,
      postal address, terms and privacy, www.), shown the DNS it needs, added to host.json and
      to Caddy as a site block of its own, checked, proved by a restart, put back if refused;
      flags for the answers without a terminal; `tools/tenant_edit.py`, tested in CTest.
- [x] Stalwart is provisioned only when something it is made from changed or it isn't up (a
      fingerprint kept beside its scripts); `--reprovision-mail` forces it (024 § 7).
- [x] Backups never enter subtrees they don't hold (tmp/, build caches), and name the path,
      owner, and mode of anything they must read and can't; every deploy gives storage back
      to the host's user (`find -execdir chown -h`); the audit's `storage` check; tests.
- [ ] More checks as operating teaches them: certificates' expiry, disk, the backup key and
      vault key copied off the machine.

### Phase 29: reads, caching, and performance reports (037)
- [x] GETs and HEADs change nothing: writes and effectful calls refused, reads begin
      deferred beside a writer; the leads box's mailed link confirms by a button; tests.
- [x] Per-call time split (queue, box, lock wait, statements, commit, calls out, render, bytes,
      refused writes) in the access log and per route for an hour; per-statement statistics
      with SQLite's counters; `perf_report` with findings (cacheable, missing_index with the
      index, lock_wait, get_writes, subscription_churn, cache_mismatch) and `perf_statements`;
      the panel's Performance view; tests (037 § 7).
- [ ] Database versions; the route `cache` field with checks; 304s without the box;
      `cache_status`, `cache_clear` (waiting on 037 § 9's decisions).

- [ ] Per-call time split and per-statement statistics; `perf_report`, `perf_statements`.
- [x] Database versions (moved by the host's commits; PRAGMA data_version for outside
      writes); the route `cache` field (by data or wake, fresh-ms, browser-ms, sampled checks),
      validated at upload; entries keyed by the signature under the host's budget; 304s
      without the box; `cache_status`, `cache_clear`; tests (037 § 3 to § 5, 2026-10-31).
- [ ] A subscribe route's GET served from its group's answer (037 § 6).

### Phase 30: source in the panel, and its history in the bucket (020 § 9 to § 12)
- [x] Builds and deploys kept with their logs; deploys and the box versions each uploaded;
      `source_tree`, `source_box_history`, `source_job` by project; `version_list` names a
      version's source revision.
- [x] The panel's Source view: projects, revisions, colored diffs, files with line numbers,
      build logs, and a box's versions back to their source.
- [x] The mirror: every revision as a sealed `git format-patch` patch (binary files as git
      binary patches), every deployed revision as a sealed snapshot with its deploys and
      logs, under `source/` in the backup bucket, never rotated; `goober-host source-mirror`
      reads it back; `git am` replays it (tested).
- [ ] Untried against real S3, like the rest of the backups.

### Phase 31: grants as a box's limits, down to the table (008 § 4.1)
- [x] Every way into an ungranted table or column refused (subqueries, joins, CTEs,
      `RETURNING`, upserts, `sqlite_master`, `pragma_*`, views, triggers, temp tables,
      `ATTACH`), probed in one test.
- [x] Use recorded from the authorizer per box version; `grant_usage` compares grants with
      use (unused tables, writes, columns; `true` where a list would do, with the list).
- [x] The panel's graphs show each database's tables with the operations granted, dashed
      while unused; a box's Grants card.
- [x] Upload advice for `update: true` on wide tables; `box_guide` says to grant only what a
      box uses.
- [ ] Use is kept in memory since start; a long window (kept across restarts) would make
      `unused` mean more for routes that run rarely.

### Phase 32: host ids, and jobs that move data (038)
- [x] The id service: a counter in `storage/ids/ids.db`, ranges of 10,000 vended durably,
      a first start past every stored id (and from 2^32 + 1), `ids_status`, `goober-host ids
      bump`, and rehydrate's jump; tests.
- [x] Users, invites, and uploads take their ids from it.
- [x] The `id` column type: keys stamped by the host (`DEFAULT (goober_id())`, triggers that
      refuse a key a box names or changes), `ids` in `goober_sql`'s answer, ids as strings in
      JSON, warnings for keys and references that aren't ids, `box_guide`; tests.
- [x] Jobs (`routes.job`): operator-started, dry runs on copies required first, batches with
      a kept cursor that resume after a restart, pause and go on, `job_*` tools, the panel's
      Jobs card, `box_guide`; tests.
- [ ] The example boxes' schemas moved to `id` keys (new schema versions).
- [ ] Operator tools take and give ids as strings (attachments, invites, users), as 021 says.
- [ ] Identity events, the outbox, approvals, and other host tables still number their own
      rows (038 § 11).

### Mail, seen from the tools (a site's engineers' asks; 018 § 7, 024 § 7)
- [x] `mail_template_send_test`'s mail shows in `mail_activity` (`test: true`); dev mail's log
      lines carry the tenant and status like SES's and SMTP's.
- [x] `mail_domain_check`: MX (this host's? port 25 tried on its own address only), SPF, DMARC,
      and SES's identity, verification, and DKIM tokens with the records to add; tests on DNS
      answers parsed from wire bytes, and SES against the stand-in.
- [x] `host_health.smtp_listener`: the banner on 127.0.0.1:25, or why not.
- [x] `mail_route_check` (the hook's own matching) and mail addresses in `box_list`.
- [x] A per-sender daily limit as a `box_guide` recipe (the human chose boxes over a manifest key).
- [x] Postal-address refusals and `host_health` say a person sets it at deploy or in host.json;
      no tool sets it (the human's choice).
- [ ] `mail_domain_check` untried against real DNS and SES.

### Phase 33: deleting an account (021 § 6)
- [x] The person deletes their account on `/identity/account` (typed `DELETE`), or an operator
      with `user_delete` (audited, tenant-scoped); sessions, grants, roles, and codes end; the
      address leaves the realm; the id stays a tombstone; the same address may sign up anew.
- [x] `routes.identity` `deleted`, called as nobody without the address; each box's answer is
      its acknowledgement; `deletions` and the panel show who hasn't, and what is overdue past
      30 days; `box_guide`; tests.

### The engineers' friction, 2026-10-30: source and box lifecycle
- [x] Staged commits: `source_stage` builds one commit over several calls, kept in source.db
      for an hour; `source_commit {stage}` commits it whole (020 § 13); tests.
- [x] `schema_check`: schema_put's checks and warnings, nothing stored; a build's "isn't
      stored" error points at goober.project.json's `schemas`; tests.
- [x] `version_upload {activate: false}` stores a version dark for version_promote; tests.
- [x] `box_disable {box, why}` / `box_enable`: a box out of service and back, kept across
      restarts, in version_list and the change log; tests. One route alone: deploy a version
      without it.
- [x] A call that may just return (a timer, an identity event, mail) no longer logs
      `no_response` in the box's log; test.
- [x] schema_put, the key refusal, and `box_guide` say a natural key is a unique index, not the
      primary key.

### Content: etags, templates, Vary, change ids (a site's engineers, 2026-10-30; 031 § 3, 007 § 8)
- [x] Every tool says which etag: `file_etag` (stored, for `if_etag`) or `body_etag` (served);
      `etag` kept as it was.
- [x] Templates: `file_etag` in `template_get` and `template_list`, `if_etag` on `template_put`
      and `template_delete`, templates and partials in `list_etags`; tests.
- [x] Templated box routes send `Vary: Accept` on every answer, merged with the box's; test.
- [x] Write tools answer the `change_ids` they made; test.

### The engineers' questions, 2026-10-30 (late): moving routes, dry runs, the guide's answers
- [x] A route or mail address moves between boxes: a dark version that clashes with a live box
      is stored with a warning; box_disable the old, version_promote the new; box_enable on the
      old is refused while the new holds the names, saying how to roll back (005); test.
- [x] `version_upload {dry_run, schemas}` checks a manifest against schemas not stored yet; test.
- [x] `box_guide`: how path and mail-address parameters are decoded (tested), the exact list of
      SQL functions (json_each and json_tree included; tested), ids from before the service and
      what an empty `ids_status` means (now with a `note`), calls that may return without
      answering, and that `box_render` runs neither the box nor the gate.
- [x] Box SQL has no clock (the human's call, 2026-10-31): 'now', CURRENT_TIMESTAMP and its
      kin, and date functions with no value are refused, and the statement is undone (a VFS
      that interrupts a box statement asking for the time); operators keep the clock; tests.

### Box flags (039)
- [x] `"flags"` in the manifest (a closed set with defaults and optional values), the
      `goober_flag` import (and `goober::flag` in Rust), values per tenant and box kept through
      the host WAL; `flag_set` (audited, change log, approvals) and `flag_list`; what each call
      read in the access log; the panel's Flags card; `box_guide`; tests.

### Databases for migrations, and drops only a person makes (008 § 11; 011)
- [x] `db_create` (stored schemas, before any box binds it), `db_snapshot`/`db_snapshots`
      (online backup, SHA-256, row counts; 100 files and 2 GiB a tenant), `db_restore_to_new`
      (never over an existing database), `db_unbound`; tests.
- [x] Drops in the panel only, by host:owner, the name typed: a database, a table, a
      snapshot, or retiring a schema; refused while any box (active or disabled) binds it;
      snapshot first; audit log and change log; retired schemas refused at upload; tests.
- [x] A column's `"not-a-reference": true` silences the reference warning; tests.
- [x] Types: `const` accepted; `pattern` refused until the host has a linear-time regex
      engine, with that reason in the error and `box_guide`; tests.
- [ ] A linear-time regex engine, so `pattern` can be accepted.

### Mail senders as user ids (024 § 5; 038 § 10, decided 2026-10-31)
- [x] The host verifies DKIM on mail in (rsa-sha256, ed25519-sha256, both canonicalizations;
      rsa-sha1, l=, testing and revoked keys refused); an aligned pass makes `sender`, else
      `sender_why` says why; tested against RFC 8463's example and independently signed RSA.
- [x] A verified sender with an account (not deleted, not disabled) arrives as `from_user_id`,
      in the body and in `mail`; the box still runs as nobody; `box_guide` says how to use it.
- [ ] SPF isn't evaluated: mail authenticated only by SPF stays unverified. Untried against
      real providers' mail through Stalwart.

### Deep links through sign-in (006 § 2)
- [x] A gated page's `#fragment` survives signing in: the sign-in page's one hash-allowed
      script puts `location.hash` into `return`, `safe_return` keeps a well-formed fragment,
      and the final 303 lands on it; tests. Untried in a real browser.

### Try before live (2026-10-31)
- [x] `route_try`: any stored version's HTTP route, as nobody or as an account, through the
      real gate, checks, template, and headers; GETs read-only on live data, writes on
      throwaway copies with rows before and after and what would be queued; marked "try" in
      the access log and left out of traffic and performance; `box_guide`; tests.
- [ ] Tries of MCP tools and mail routes (only HTTP routes now).

### Content deploys checked before they're live (a site's engineers, 2026-10-30; 031 § 4–5)
- [x] `content_deploy {dry_run: true}`: every check, then each URL rendered signed out from the
      would-be files and linted; nothing stored; never waits for approval; its body_etag is
      the one the deploy serves; tests.
- [x] `content_stage` builds one deploy over several calls (a draft per operator and tenant,
      kept an hour, in storage); `content_deploy {stage: true}` writes it all at once, and an
      approval hold shows every staged item; tests.
- [x] Items say what a visitor should get (`expect_status`, `expect_location`), so gated pages
      verify; files under `_` aren't fetched; `page_render {as: "signed_out"}` previews the
      303; `page_lint` lints an unsaved body; title and description lengths count characters,
      not bytes; tests.

### Reviewing changes to boxes (005 § 9.1)
- [x] `version_diff {box, from?, to?}`: two stored versions compared in one pass (routes of
      every kind, grants per table, column, and operation, services and methods, domains,
      flags, libraries, templates, limits, module and types hashes), each change classed
      widens, narrows, or neutral; `version_list` shows `stored_at`; tests.
- [x] Every `version_upload` (live, dark, dry run) answers `review` and `widens` against the
      live version; a held upload shows its widens in the panel's Approvals card; tests.
- [x] `version_health {box, minutes?}`: each route of the live version against the one it
      replaced (calls, failures, p50/p99, from the access log), with findings and the
      rollback; never rolls back by itself; tests.
- [ ] `version_health` reads `access.log` and `access.log.1` only, the last 200,000 lines of
      each: a long window on a busy host sees only what they hold.

### Phase 34: engineering practice (040)
- [x] `route_try`: a stored version's HTTP route through the real request path, as a visitor
      or an account; GETs read-only, writes on copies; tests.
- [x] Upload reviews (`review`, `widens`), `version_diff`, `version_health`; tests.
- [x] A snapshot before every real job run; `if_etag` on every content write; integer
      arguments accept digit strings; `whats_new` from `host-src/CHANGES.md`; tests.
- [ ] Decisions in 040 § 5: widening uploads waiting for a person, automatic rollback
      (recommended no), a warning when promoting an untried version, 420's schema evolution,
      deploy cadence. Change sets: decided 2026-10-31 (build them) and built (phase 35, 042).
- [x] Tries for MCP tools and mail routes (on copies; the hook's own matching and reply;
      a try's sender never verified); `version_health` over every local access-log file by
      the window, within a budget; route_try's observer rule tested, and enforced for the panel
      too (a try is a look only as an HTTP GET or HEAD).
- [x] Tries for timers (`route_try {timer, at_ms?, row?}`, on copies; 014 § 7); box calls
      take the tick's time as `now_ms`, so the blocking timer tests run on a simulated clock
      with nothing reading the wall clock; tests.
- [x] `version_promote` answers `tried` and warns, never refuses, about a version nothing
      tried (040 § 5 decision 4, decided); tries kept in `jobs.db`; tests.
- [x] The real driver on the real clock, apart from ctest: `goober-temporal`, `just temporal`,
      and a daily systemd user timer (`host-src/tools/temporal-daily.sh install`) logging each
      fire's drift to `temporal-logs/` (014 § 8).

### Phase 35: change sets (042)
- [x] `changeset_create`, `changeset_add` (schemas, versions stored or uploaded dark, content
      merged by path or copied from `content_stage`, flags), `changeset_show`, `changeset_list`,
      `changeset_discard`; drafts never wait for approval.
- [x] `changeset_preview`: each member's own dry run (schema_check, version_upload dry run with
      the set's schemas or the review against the live version, tries through route_try,
      content_deploy dry run, flags against the box as it will be) and one list of widenings.
- [x] `changeset_apply`: preview again, snapshots of the databases the versions may write, then
      schemas, versions, content, flags, keeping what each replaced; a failure undoes what applied;
      the draft version pinned before an approval hold; the person approving sees the preview.
- [x] `changeset_rollback`: reverse order, files byte for byte, versions back (disabled boxes
      disabled again), flags back, schemas left (they only grow); refused over later changes
      unless forced; tests for apply, a failure partway, rollback, and a preview storing nothing.
- [ ] Member kinds for 420's schema evolution, when it lands (042 § 2's seam).
- [ ] A panel page for change sets (the read tools are callable from the panel already).

### Phase 36: schema evolution (420; 041)
The human, 2026-10-31: "Let's do schema changes next."
- [x] `"follows"`: a schema's next version, in one line per schema; `plan_step` classifies
      every change (expansion, contraction, indexing, emulated, forced, refused) with a
      sentence and 420's consequences; a key change is refused at `schema_put`; tests.
- [x] Steps applied in place, in order, on each database: rebuilds for emulated changes
      (id triggers and indexes kept), tombstones for dropped columns and tables (older boxes
      read the default, their writes are dropped), dropped names never reused, a snapshot
      before anything is dropped or rewritten, and a refusal when a schema outside the line
      declares the table; tests.
- [x] A person approves a step that drops or forces in the panel (`schema_approve`, audited,
      in the change log); uploads naming a held schema are refused; `db_unbound`'s
      `held_schemas`; `schema_check` says what each database would lose; tests.
- [x] Upgrade boxes: `routes.upgrade` (rows handlers; pure: nothing else in the box, no clock,
      a fixed seed), `upgrade_dry_run` on copies naming failing rows, `upgrade_start` after a
      passed dry run and the approval, snapshot first, refused while a box pinned to the old
      version uses the table; the box guide's "Changing a schema"; tests.
- [x] A data engineer's gaps, 2026-10-31: `schema_apply` applies a stored schema's line to one
      database now (dry run first; snapshot first; each step reported), since schemas apply
      lazily on the first call that opens a database; `version_promote`, a live upload, and
      `box_enable` answer `schemas` (applied or pending per database); annotation-only changes
      show as kind `annotation`; a forced step on tables empty everywhere, with no older box
      writing them, needs no person (041 § 6.1); a walk of several versions snapshots before
      a later step's rewrite too (it didn't); `count(*)` and other column-less reads work
      under any read grant; tests.
- [ ] 041 § 10's decisions: `follows`, tombstones (physical removal of columns not built),
      approvals for drops, `writes`/`reads` handlers (waiting for named writes), forced
      defaults and unique indexes, upgrades run like jobs.

### Phase 37: errors, as visitors see them and as boxes cause them (007 § 13, 028 § 4.1 to § 4.3)
Asked for on 2026-10-31: make custom 404 and 403 pages clear to the engineers, keep errors out of
the icicle, and give the panel one view of errors from outside and one of how boxes fail.
- [x] Error pages are templates in the site's layout (front matter, partials, `{{status}}`),
      rendered for nobody; `error-message/` is never a page of its own; `page_put` refuses it;
      a box's empty 4xx gets the site's page; documented in site_guide, box_guide, and
      `content_put`; tests.
- [x] The icicle (`uri_tree`) keeps errors the host answered before any box ran out
      (`(refused)`, `(not found)`), and box-to-box calls; a box route's own 404 stays on it;
      tests.
- [x] `error_report` and the panel's Errors view: 4xx and 5xx by status, place, maker
      (`error_by`), and referral, from rollups beside the traffic ones; tests.
- [x] `box_failures` and the panel's Box failures view: every box call and each way it
      failed, by class and group (call, sql, outbox, internal, answer), with the latest
      messages; from `storage/operations/failures.db`; tests.

### Phase 38: engineers' gaps after the schema work (2026-10-31)
From the data engineers and a site's engineers, the items outside schemas:
- [x] `job_dry_run {version}` runs a stored dark or older version on copies, counted as a try;
      `job_start` stays on the live version; tests.
- [x] `box_failures` keeps failed tries and dry runs apart under `tries`, never in the rates;
      `job_failed` for a batch the host couldn't take; the panel lists them; tests.
- [x] `version_get` answers `module_sha256` and `module_bytes`; `version_upload` answers
      `module_sha256`; tests.
- [x] `route_try {internal, caller, arguments}` calls an internal route as its caller would,
      through the same request checks (`internal_request`), on copies; internal routes shadow
      no site path; documented in box_guide and 016 § 3.1; tests.
- [x] A deep link's `#fragment` through every return= flow: `/goober/keep-fragment.js` and the
      built-in `keep-fragment` partial in the base template; site_guide "Deep links"; tests
      (the script itself checked against a stub DOM by hand).
- [x] `operator_scope` names the operator every log records, and tells a holder of the shared
      `operations.token` to get its own; HUMAN.md says to mint one token per agent; tests.

### Phase 39: four decisions from the engineers' asks (2026-10-31)
The human chose each as recommended:
- [x] Roles a box grants and revokes (013 § Granting and revoking roles; 006 § 3.1): `grantable`
      and `revocable` on HTTP write routes with requirements, `goober_role_grant` and
      `goober_role_revoke` (Rust `role_grant`, `role_revoke`), applied after the commit, refused
      for agents and host identities, bound scopes checked at upload, self-revoke opt-in;
      widenings in the review; realm and host audits; pages gate on them; tests.
- [x] Named savepoints in box SQL (008 § 6.1): `SAVEPOINT`, `ROLLBACK TO`, `RELEASE` inside the
      host's transaction; `goober_` names and unopened ones refused; a job step undoing its
      writes and committing a FAILED marker; tests.
- [x] `"client-ip": true` on write routes (011 § 3.1): `client_ip` in the request document, a
      widening in the review, an audit line per call with the address hashed; tests.
- [x] Column `description` and `references` (008 § 11): checked, annotation steps,
      `db_describe` and the panel's database view; tests.
- [ ] MCP tools that grant or revoke (accepted, not built: an agent's call isn't a person's act).

### Phase 40: exports for a person (2026-10-31)
- [x] `db_export` (008 § 7.1): a query's rows as a CSV sealed under the vault key on the server,
      kept 7 days, out of backups; `goober-host export list|get|delete`; audited; never waits,
      never for observers; tests.

### Phase 41: code and security review (2026-10-31)
The work of 2026-10-29 to 2026-10-31, reviewed (043.CodeSecurityReview.md):
- [x] `if_etag` held from check to write by one host lock across every content write; a race test.
- [x] `goober-host export get` unseals inside storage and writes `--out` with `O_EXCL | O_NOFOLLOW`,
      mode 0600; a link test.
- [x] A proxied client address must be an IP literal; a rate-limit test.
- [x] At most 16 role changes per box call; a test; a try on a granting route changes no roles.
- [x] A broken error page serves the host's own page, never its source; a test.
- [x] A manifest warning when a route can grant `owner`; a test.
- [x] Decisions for the human (043 § For the human): trusted proxies and roles that gate their
      own route decided and built in phase 44.
- [ ] Agents granting roles: still refused; the human's call.

### Phase 42: performance and operations review (2026-10-31)
The last two days' work measured and reviewed (`design/machine/044.PerformanceOperations.md`):
- [x] The log dive reads each file back from its end: the newest 200 of a 115 MB day in 10 ms,
      not 5.5 s (`log_search`, `access_log`, the Logs view, `version_health`); tests.
- [x] Try and upgrade copies a crash left behind are swept at start; an upgrade dry run's
      copies go on a throw too; tests.
- [x] `/goober/ready` has a `disk` check (free and total; low under 10% or 2 GiB; failing under
      256 MiB); tests.
- [x] Expired exports go in the hourly housekeeping; `export get --out -` writes to standard
      output for fetching over ssh; tests. HUMAN.md and READINESS.md corrected.
- [x] A cap on try sizes (§ 4.2): decided and built (045, phase 46). Retention for change sets
      (§ 4.3): decided and built (042 § 9, phase 44). Restore drills (§ 4.4): postponed by the
      human until a product is done.
- [ ] Alerts that reach the human (044 § 4.1): waiting on the human.
- [ ] The access-log writer's lock (§ 3.1), the tailer's first run (§ 3.2), and an index for
      `changeset_list` (§ 3.4): found, not built (still so on 2026-11-03).

### Phase 43: service graphs, external services, services in the data flow (2026-10-31)
The human asked for key graphs of the service, a way into external services' metrics (mail
first, then any), and the services boxes use in the data flow (028 § 4.4, § 4.5, § 6):
- [x] Service rollups from the egress and mail logs: calls, failures (4xx, 5xx, no answer),
      latency, bytes, outbox deliveries per service, method, and box; failures by status; the
      newest 100 failures per service (30 days then; 7 days since phase 46); tests.
- [x] The outbox's queue depth sampled every tick (gauges, the minute's largest then; each five minutes' since phase 46), and the
      mailer's line timed and naming the realm of the host's own mail; tests.
- [x] `service_report {window, tenant?, service?, latest?}`: a read tool with a scope rule, kinds
      (external, mail, web, push, mailer), retries and dead letters, the mail limits and what
      each tenant sent, mail in, and backups; tests.
- [x] The Services view, with a page per service; the Overview's key graphs (requests, error
      rate, latency, box failures, calls out, the outbox, mail); tests.
- [x] The data flow's service nodes carry their numbers and open their page; the host's own
      calls come from its routes; the mailer sits behind boxes' mail services and the host's
      own mail; tests.
- [ ] Bounces and complaints from the mailer (SES notifications), not received by the host yet.

### Phase 44: proxies on loopback, clearer warnings, change-set retention (2026-10-31)
The human decided 043's first two items and 044's retention:
- [x] With `listen.behind-proxy`, `listen.address` must be loopback (127.0.0.0/8 or ::1): the
      config is refused otherwise, so `goober-host check` and a deploy stop before starting;
      setup asks only for loopback in production; a test.
- [x] A warning when a route can grant a role the box itself requires, quiet for delegation
      (006 § 3.1); the role, schema-key, and dark-upload warnings each say the risk, the
      consequence, and the fix; tests.
- [x] Change sets kept 90 days after their last change (applied, failed, rolled back), drafts
      and discarded ones 30; pruned hourly with an audit line; `deletes_at` in show and list
      (042 § 9); a test.

### Phase 45: graphable health on /goober/ready (2026-10-31)
The human asked for health an outside observer can graph (028 § 4.6):
- [x] A five-minute pulse in memory (operations `Pulse`): requests by status class with latency,
      box calls and failures, mail sent and failed, calls out and failures; tests.
- [x] `health` in `/goober/ready`: ratios, latencies, ages, and gauges (outbox depth, oldest
      age, dead letters; workers; disk; backup ages; log archive queue and write errors), never
      volumes, at most once a second, no log reads; tests.
- [x] `?format=prometheus` (or a scraper's Accept): the same as Prometheus text, always 200,
      `goober_ready` and `goober_check_ok{check}`; tests; HUMAN.md's "Watch it from outside".
- [ ] Counts behind the operations token, if the human wants volumes graphed too.

### Phase 46: five-minute traffic and size limits (2026-10-31)
The human: "What is Try? We should have a general rule about size limits. ... just five minute
approximations is good. I don't want traffic storage bloating the disk." (045.Limits.md):
- [x] Traffic and box failures in five-minute buckets kept 7 days, replacing minute (48 hours) and
      hour (400 days) rows; windows 1h, 12h, 7d; old files migrated and vacuumed; the WAL cut
      back; a week of a busy site measured at 11.6 MiB; tests.
- [x] `limits` in host.json: `try-bytes`, `exports-bytes`, `traffic-bytes`, `snapshot-bytes`,
      `snapshot-files`, `logs-bytes`, `free-bytes`, `tmp-hours`, with defaults and floors; tests.
- [x] Tries, job and upgrade dry runs refused past `try-bytes` or `free-bytes`; exports past
      `exports-bytes`; snapshots past their limits with a warning from 80%, never deleted;
      `traffic.db` drops its oldest hours past its budget; tmp swept hourly; tests.
- [x] A `limits` check in `/goober/ready` and `host_health` (tenants named only for operators);
      what a try is, in the box guide, `route_try`, and 045; tests.
- [ ] `logs-bytes` enforced (reported only), and a budget for the source build cache.
- [x] Change-set retention (90 days applied, 30 days drafts and discarded), with change sets:
      built in phase 44 (042 § 9).

### Phase 47: box versions archived, then deleted after 400 days inactive (2026-11-01)
The human: "box versions archive for liability, they get deleted if inactive after 400 days."
(045 § 3.1):
- [x] A life record per version (stored, stored_by, live periods, inactive since, archived),
      written through the WAL with the change that caused it; versions from before start their
      time at the first pruning; the change log skips life records and tombstones; tests.
- [x] Archived 30 days inactive (kept, read by version_get and version_diff, refused by tries,
      dry runs, and promotion), deleted 400 days inactive with a tombstone; never the live
      version, a disabled box's, the newest 3 that were live, or a kept change set's; hourly;
      audit lines; `limits.version-*`; tests.
- [x] `version_restore {box, version, why}`; version_list's state and dates; version_get's
      tombstone; the panel's box page; tests.

### Phase 48: log velocity and upload volume (2026-11-01)
The human: "a velocity check on logs such that there is a dashboard when log volume grows.
Ultimately, I don't want too much uploaded." (032 § 10, 019 § 9, 028 § 4.7):
- [x] Every log line counted by log, tenant, box, and route: five-minute rows 7 days, a total
      per log per day 90 days, days before counting seeded from the rotated files; tests.
- [x] `log_velocity {window?, log?}`: growth over the median of the 7 days before, `grew` at 3×
      and 1 MiB, who writes the most, and the 7-day projection against `limits.logs-bytes`; a
      read tool for host operators; tests.
- [x] Warnings in /goober/ready's `limits` (a box's log unnamed for the public); `health.logs`
      growth ratios and the projection's share; `goober_log_growth_ratio{log}` and
      `goober_logs_projected_budget_ratio`; tests.
- [x] Uploads counted per UTC day and stream; `limits.upload-bytes-per-day` (1 GiB; 0 off):
      past it, log archives (unless queued a week), increments, and the source mirror wait for
      the next day, the nightly and attachments never; an `uploads` limit warning from 80%;
      `backup_status` answers `uploads` with 30 days and what the bucket held; tests.
- [x] The panel's live statistics (`traffic.db`, `failures.db`) left out of backups; tests.
- [x] The panel's **Logs and uploads** view; a test that it loads for an observer.
- [ ] The view checked in a browser.
- [ ] zstd or `gzip -9` for nightlies and log archives (a format change: the human's call).

### Phase 49: the operations account (2026-11-03)
The human: "Since I've done a bunch with operations, make sure the design documents reflect all
the operational insights." (046.Operations.md):
- [x] 046: the stack, the deploy, what to watch and where, one table of what is kept (on the
      machine, in memory, in the bucket), backups and uploads, log growth, a playbook, the
      lessons of 040, 043, and 044, the open operational decisions, and where operations depart
      from 099, 300, 305, 663, 390, 035, and 041.
- [x] Stale statements swept from the machine docs, HUMAN.md, READINESS.md, this file, and
      the operations package's QUALITY.md: the rollups' old retention, Litestream, change sets
      and box versions as never pruned, the 30-day window, approvals, and verified senders.
- [x] What 045's table missed: the local nightly copies (`backups/`, 14 nights, no budget), the
      change log, source projects, and `jobs.db`; HUMAN.md's disk hint names `backups/`.
- [x] A budget for the local nightly copies, or fewer once S3 backups are on (046 § 9, A12):
      decided 2026-11-03, built in Phase 54.

### Phase 50: heat studies by endpoint (2026-11-03)
The human: "I want a way to do a study on a domain to discover heat by endpoint." It goes with
per-domain controls (047), whose numbers a study suggests (048):
- [x] `heat_study_start {domain, minutes, why}` (5 to 1440, default 60; one per domain, 4 on the
      host), `heat_study_stop {id}`, `heat_study_get {id}`, `heat_study_list {domain?}`; start and
      stop never wait for approval but aren't read tools; audited (`study.start`, `study.stop`);
      scope rules `kDomain`, `kStudy` (new: the study's tenant, checked before the call), and
      `kFiltered`; tests.
- [x] One hook beside the access log and live statistics: one atomic load when no study runs;
      requests keyed by endpoint (a box route's declared pattern, also when the host refused it;
      an MCP tool; a page's path; `(not found)`, `(refused)`; host paths folded); tries, the
      panel, the operator API, and the host's own calls left out; `bytes_out` from the one
      `Finish`; tests.
- [x] Per endpoint: requests per minute, each client's busiest minute (p50/p99/max, exact to 256
      clients at once, then folded; distinct clients by HyperLogLog past that), peak concurrency
      and per client from finished requests (exact to 64 at once), latency, heat (time serving,
      fuel), bytes, status mix, client classes; 500 endpoints tracked, busy ones promoted, the
      rest in `other`; memory measured (about 11 MiB for a day of 500 endpoints); tests.
- [x] The report: ranked by heat, requests, and bytes; suggestions as `control_set` arguments in
      observe mode with each number's reason (rate by client, by all when the heat is spread,
      concurrent, body-max-bytes, timeout-ms); keyed hashes only; at most 256 KiB; tests.
- [x] Saved each minute to `operations/studies/<id>.json`; time up, stopped, and the host
      stopping end it; a crash leaves it `interrupted` at its last save; kept 30 days and within
      `limits.studies-bytes` (64 MiB), oldest first; in the `limits` check; tests.
- [x] The panel's **Studies** view; a test that it reads and can't start one.
- [ ] The view checked in a browser.
- [x] 047 merged: suggestions in `control_set`'s shape (`endpoint: {id, match}`, `set`); MCP tools
      got none, since 047 matched paths; since Phase 52 they match as `TOOL /<name>` (048 § 4.3).
- [x] The five decisions (048 § 11), made in Phase 54.

### Phase 51: per-domain controls (2026-11-03)
The human: "I want rate limiting, concurrent limits, and other operational controls per API per
domain with the ability to have endpoint override. Each override becomes something that can be
monitored as well to determine effectiveness." (`design/machine/047.Controls.md`):
- [x] The `controls` package: properties parsed strictly (`rate` by client, user, or all;
      `concurrent`; `body-max-bytes` and `timeout-ms`, only lower; `closed`; `"off"`), `"METHOD
      /path"` matchers sorted by specificity, the per-property merge across host, domain, API,
      and endpoint, `enforce` and `observe`; the gate's buckets, in-flight tickets released on
      every path, and five-minute rows; reports with effects and verdicts; tests.
- [x] host.json `controls.defaults`, checked at load and on reload; tests.
- [x] `control_set`, `control_remove`, `control_list`, `control_report`: stored per domain
      through the WAL, audited, in the change log (`control`), scoped by the domain's tenant,
      held by approvals, live on the next request; tests.
- [x] The request path's one hook after the host-wide shield: 429, 503, 413, and closed's
      status through the host's error page or JSON (closed's message kept); the access log's
      `control`; `timeout-ms` to box calls on routes and `/mcp`; tests.
- [x] Rows in `traffic.db` within `traffic-bytes` (045's table); `health.controls` ratios and
      their Prometheus lines; tests.
- [x] The panel's **Controls** view; the change log's `control` kind.
- [ ] The view checked in a browser.
- [ ] Requests per day, and the other open decisions in 047 § 12 (alerts on verdicts: the
      human, 2026-11-03, "don't need it yet").

### Phase 52: box limits per route, and operators override at any time (2026-11-03)
The human: "(4) I just want rate limit reached." "(5) don't need it yet." "(7) operators can
override at any time since a control may be bum." "Also, manifests can set an override per
operation as well so each box has fuel/limits that are enforced by the host."
(`design/machine/047.Controls.md` § 3, § 9, § 13):
- [x] Every rate and concurrency refusal says only "rate limit reached" (page and JSON, no control
      id, level, or bucket), the host-wide limiter, anonymous writes, subscriptions, and the
      operator endpoint's bad-token budget too; 413 and closed as they were; tests.
- [x] A route's `limits` in the manifest (`fuel` on every route; `rate`, `concurrent`,
      `body-max-bytes` where a client calls), checked at upload by the manifest package and by
      the host against its own limits; tests.
- [x] A fifth level, `box`, between an API and an override: compiled per live set, enforced per
      tenant per route, monitored as `box:<box>/<route>`; `fuel` as a control property through
      the call's fuel (the trap path); tool calls checked in `/mcp` with `TOOL` overrides; tests.
- [x] `version_get`'s `limits`, `version_diff`'s per-property changes, `control_list` and
      `control_report` showing the box's limits from its manifest, box_guide's "Limits per
      route"; tests.
- [x] The panel's Controls view edits for `host:owner` and `host:operator`: mode toggle, edit,
      remove, add override, override a box's limits; `panel.control_set` and
      `panel.control_remove` audited, in the change log, never held; observers refused; tests.
- [x] `just products-e2e` and `just terminal-e2e` on a host of its own.
- [ ] The editing checked in a browser.
- [ ] Two new decisions (047 § 12, 5 and 6): box limits looser than an API's control, and two
      body limits.

### Phase 53: MCP's strict rate and fixed queue (2026-11-03)
The human: "we should assume agents may behave badly. Beyond a strict rate limit, MCP should
also have a queue for operations to front-load. The queue should be fixed such that we aim to
maximize reliability." Refusals say only "rate limit reached" (`design/machine/047.Controls.md`
§ 13):
- [x] Who an agent is: a bearer token's OAuth client and person on `/mcp`, the operator's name on
      the operator MCP, the client address until a token is known good; tests.
- [x] A strict rate per agent before anything is queued (`/mcp` 120 a minute, burst 30; operator
      600, burst 120), each call of a batch counted, cheap methods a fifth, a batch past the burst
      a 400; beneath the domain's controls; tests.
- [x] A fixed queue: 2 running and 32 waiting per agent (128 on the operator MCP), first in first
      out, round-robin across agents and queues, half the box threads per queue and a quarter
      always left to everything else, 30 s (120 s) at most waiting; a waiting call holds no
      worker; tests, with a flood that doesn't starve a polite agent or the pages.
- [x] Every way out releases its slot: the finish, a dropped finish (a throw), the wait limit, a
      client gone while waiting (the HTTP server's new `peer_gone`), the pool refusing, the host
      stopping; a call held for approval holds no slot; tests.
- [x] Monitoring: `mcp_queue_5m` rows in `traffic.db` within `traffic-bytes` (045's table),
      `mcp_queue_report`, `control_report`'s `mcp_queue`, the panel's Controls view, and
      `health.mcp` ratios with their Prometheus lines; tests.
- [x] Guides, tool and server instructions, HUMAN.md, and CHANGES.md say it in a paragraph.
- [ ] The view checked in a browser.
- [ ] Three decisions (047 § 14.10): the per-address `mcp` bucket, alerts, and fixed constants.

### Phase 54: heat studies made lean; local nightly copies kept by policy (2026-11-03)
The human, on the heat study: "(6) Clean it up for performance, don't worry about internal, and
make it crisp and clean." On the local copies: "For (1), I like that policy and keep it simple."
- [x] Host-internal paths (`/goober/*`, CORS preflights) aren't studied at all; the `host` API
      is gone from studies (048 § 3.1, decision 2); tests.
- [x] The request path: running studies in four lock-free slots; one lock per study, held about
      100 ns; endpoints keyed by a hash of their parts, their names built once; a client's
      keyed log hash made once per endpoint it asks, not per request; no domain-wide client
      table or concurrency ring. Measured (048 § 3.8): a recorded request about 100 ns (was
      380 to 580), the whole hook about 290 ns (was about 1,230), nothing running 2 ns; tests
      that print each number.
- [x] The report cut to what finds heat and sets controls: client classes, fuel, the ranks
      lists, per-endpoint series, the domain's busiest-minute and concurrency, and the
      candidates' bookkeeping are gone (048 § 12); top clients come from the endpoints' tables,
      each with the endpoint it asked most; the Studies view to match.
- [x] Decisions 1, 3, and 4 of 048 kept as recommended; decision 5 decided: an MCP tool's
      suggestion matches it as `"TOOL /<name>"` on api `mcp` (047's tool match); tests.
- [x] `goober-host backup DIR`, for a DIR named YYYY-MM-DD, keeps its dated siblings to the
      newest 3 with `backup.s3` set and 14 without; nothing else beside it is touched;
      setup's `goober-backup.service` no longer runs `find` (an old unit's is harmless); tests.
- [x] `local-copies` in the `limits` check of `/goober/ready` and `host_health`: how many, their
      bytes, and how many are kept; no budget, as the host doesn't own them (045, 046 A12); tests.
      (Since phase 55, `host_health` only: the public `/goober/ready` gives shares, no counts.)

### Phase 55: the November review (2026-11-03)
The human: "Do a code review, performance review, and security review please." Three reviews of
2026-11-01 to 2026-11-03's work, the fixes, and the decisions left
(`design/machine/049.ReviewNovember.md`):
- [x] Security M1 and L4: one integer parser for scope rules and tools; `kStudy` refuses an id of
      another shape and names no tenant; the operator MCP normalizes integer and boolean
      arguments before the policy and the tool; tests.
- [x] The sweep's second bypass: `kProject` checks `source_deploy` and `source_build` at the `rev`
      they build, whatever its shape; test.
- [x] Security M2 (code C1): the strict rate charges a fifth only for an exact, escape-free cheap
      method; test.
- [x] Security M3: the public `/goober/ready`'s `limits` check gives shares and ratios only;
      `host_health` keeps the detail; tests.
- [x] Security L1: a token refused with a 401 is forgotten at once; test.
- [x] Security L2 (perf P3): both 10,000-entry caches drop the stale, then the oldest sixteenth;
      `by: user` keyed by the token or session cookie, lookups bounded; tests.
- [x] Security L3 and code C8: backups prune only dated siblings holding `BACKUP.json`, and a
      trailing slash no longer skips pruning; test.
- [x] Security L5 and L6: visitor paths in heat reports folded and capped at 200 bytes; the client
      hash's IPv6 /64 documented; tests.
- [x] Code C2: logs counted once per inode, the projection without hard-linked twins; test.
- [x] Code C3, C4, C5, C6, C7: control fuel defaults, SSE streams holding their concurrent ticket,
      a study's final report never overwritten, box limits recompiled on reload, idle buckets kept
      until refilled; tests.
- [x] Perf P1 and P2: `/goober/ready` never waits on the traffic lock (max 38.1 ms before, 2.9 ms
      after) and reuses its limits report for 30 s; test.
- [x] Perf P4 and P5: version keeping in one pass per prune; indexes on `t` for the control and
      MCP queue rows; tests.
- [ ] Not fixed, proposed (049 § 5, N4): scope refusals that name another tenant, and box-name
      probing.
- [ ] Decision: box route limits only tighten (recommended), or loosen as built.
- [ ] Decision: an agent stays an OAuth client plus a person (recommended).
- [ ] Decision: heat studies never wait for approval.
- [ ] Decision: attachments count toward the daily upload budget and can delay increments.
- [ ] Decision: 14 local copies until a nightly reached S3 in the last two days (recommended).
- [ ] Decision: which fuel an operator's `fuel: "off"` gives back (the route's own, recommended).

### Phase 56: skills and playbooks (2026-11-04)
The human: "a new feature that is viewable in the ops but is entirely focused on SKILLS/Playbooks
... I want to be able to search and read skills for different roles. The operator agent can
create/delete/modify each skill/playbook." (`design/machine/050.Skills.md`):
- [x] The `skills` package: one Agent Skills SKILL.md per skill (name, description, title, kind,
      roles, body, revision, who and when), checks, reading back to the same bytes, and the
      in-memory library with search by every word; tests.
- [x] `skill_list`, `skill_search`, `skill_get`, `skill_put` (if_etag, revisions),
      `skill_delete`; through the host WAL, audited, change log kind `skill` with texts before and
      after; read back at start, a broken file skipped and named; tests.
- [x] Scope: reads `kOpen`, writes `kHost`; reads are read tools, writes are held by approvals;
      tests.
- [x] `limits.skills-bytes` (16 MiB) in host_health's limits check; config test.
- [x] The panel's Skills view: search, kind, role chips, one skill with its history, markdown
      drawn as text.
- [x] The MCP server's instructions point new agents at `skill_list {role}` and `skill_put`.
- [ ] Not opened in a browser yet: the Skills view.
- [ ] Decisions (050 § 9): free role names, focused operators can't write, writes wait for
      approval, the panel only reads, no export command yet.

### Phase 57: cleanup, drops an agent asks for and a person approves (2026-11-04)
The human: "For removing existing boxes, I want to see approvals in the operational panel such
that I can clean the machine up. I want to be able to approval database drops, box drops."
(`design/machine/051.Cleanup.md`):
- [x] The box registry drops a box: out of service, every version deleted leaving tombstones
      marked dropped, a `dropped` record; the name usable again; tests.
- [x] `box_drop` and `db_drop` (with `table`): `dry_run` checks; otherwise always held for a
      person whatever the approvals switch, approved only by a `host:owner` typing the name, the
      checks run again, the tool refuses to drop outside an approval; flags removed, databases
      kept and named; refused while another box calls it; audit and change log with
      `approved_by`; tests.
- [x] `cleanup_report`; the panel's own drop takes `kind: "box"`; tests.
- [x] The panel's Cleanup view: requests with their checks, approve by typing the name, deny;
      every box and database with Drop…; dropped boxes. Operators sends drops there.
- [ ] Not opened in a browser yet: the Cleanup view.
- [x] Decisions (051 § 8), the human on 2026-11-04: owners alone approve; drops always wait,
      except in development mode (`--local`), built; a live box drops in one step; a box drop keeps
      its databases; no undrop, backups are the way back.

### Phase 58: A/B splits and the traffic controller (2026-11-04)
The human: "I'd like the ability to train so let's get a/b traffic flow started."
(`design/human/310.Deployments.md` § Splitting traffic; `design/machine/052.Splits.md`):
- [x] The registry holds a split (`boxes/<box>/split`): a compatible candidate version (same
      routes, data, and domains), its share and salt; resumed at start; ended by a new live
      version, a disable, or a drop; the candidate kept from archiving; tests.
- [x] Requests assigned by a stable hash (user id within a domain, else the address) on HTTP
      routes and box MCP tools; both arms counted per step and since the start; the access log
      says which arm; tests.
- [x] The controller on the timer thread: guardrails (5xx delta, p99 ratio) roll back on their
      own; the ladder steps and promotes at 100%; tests.
- [x] `split_start`, `split_set`, `split_stop`, `split_report`, `split_list`; audited, change log
      actions (the operator's calls; the controller's steps are audited only), scope rules; tests.
- [x] The box page's Split and Last split cards.
- [ ] Not opened in a browser yet: the Split card.
- [ ] Later (052 § 8): subscriptions, timers, and internal calls in splits; shadowing and the
      comparison report; cost as a guardrail; splits between two boxes.
- [ ] Decisions (052 § 9).

### Phase 59: a beta site on the production host (2026-11-04)
`design/machine/053.Beta.md`, decided by the human (staging on the same host, linked to
production, promotion in-host first and shaped for a remote host later):
- [x] Step 1: `beta-of` on a domain (one beta tenant per site, its own tenant),
      `operations.beta-domain`; a beta domain matches every manifest its production domain does;
      tests.
- [x] Step 2: the registry's beta slot (`boxes/<box>/beta`), beta route tables, a box only in
      beta; `version_upload {channel: "beta"}`, `version_promote {channel: "beta"}`,
      `beta_status`, `beta_clear`; timers, identity events, inbound mail, outbox results, and
      internal calls pick the beta version for beta tenants; splits never on beta; tests (for the
      slot, the tables, a box only in beta, and inbound mail; not yet for timers, identity events,
      outbox results, or internal calls on beta versions).
- [x] Step 3: a beta tenant's mail (host and box) captured in `mail/beta/<tenant>/` (newest 2000,
      30 days, `limits.beta-mail-bytes` 64 MiB; text and html cut at 256 KiB, 054), never sent; mail from outside refused for beta; `beta_mail_list`, `beta_mail_get`,
      `beta_mail_send` (injected through the MTA hook's own delivery, its From trusted, threaded by
      in_reply_to); tests.
- [x] Step 4: from a beta tenant, service calls fail unless the service says `"beta": "allow"` and
      the method is read-only; push is captured in the mailbox; tests.
- [x] Step 5: beta-ops: the panel and the operator MCP on `operations.beta-domain` (or
      beta-ops.localhost in local mode) run every call as `beta:<operator>`, in beta's scope; so
      do `host:beta` alone and a focus on beta tenants alone. Beta's operator stages production's
      boxes only with channel "beta" (version_upload, version_promote, source_deploy), never
      disables, splits, restores, or drops a live box, works on beta tenants' content and data,
      and drops at once only what is beta's alone (the rest waits for an owner, 054); a
      fixed-tenant strategy opens its beta's database for beta, and fails for a tenant with no
      beta (054); the
      beta-ops panel looks and injects mail; the panel's Beta view (boxes, mailbox, composer);
      tests.
- [ ] Not opened in a browser yet: the Beta view and beta-ops.
- [x] Step 6: `promotion_preview`, `promotion_start` (a draft change set of beta's differing
      boxes and content), the panel's Promote view (an owner promotes at once and rolls back by
      one press); a box's beta slot clears when its beta version goes live; `content_deploy`
      checks a page given as a file where it is served; tests.
- [x] Step 7: `goober-host audit` suggests `beta.<domain>` and then `beta-ops.<domain>`; the
      deploy offers both (yes, not now, never) and proves them with a restart; audit test.
- [ ] Not built: promotion to another host (`changeset_import`), attachments in injected mail,
      `beta_ship` and `beta_copy_content` (053 § 3), a captured message naming which box or
      feature sent it, the operator OAuth issuer on beta-ops (054 § 6).
- [ ] Not opened in a browser yet: the Promote view; the deploy offers not run against a real
      machine.
- [x] Decisions (053 § 9).

### Phase 60: the review of skills, cleanup, splits, and beta (2026-11-06)
`design/machine/054.ReviewNovember2.md`, at the human's request, in two loops of four reviewers
(code, security, performance, quality):
- [x] Loop 1: beta's drops of production boxes, the approvals switch through beta-ops, pinned
      tenants opening production's data, beta mail injected outside a focus, box logs across
      tenants, beta blocking production deploys, split races, drop checks blind to beta; the
      mailbox's bytes, skills' lock, the Cleanup refresh, the beta maps' reads; docs and tool
      texts; tests (`9b3b18a`, `c893403`).
- [x] Loop 2: UTF-8 cuts, pinned beta tenants, a split's promotion over a disable, warnings for
      cleared beta slots, reloads that keep production's tables, beta timers of pinned boxes,
      beta OAuth clients bound to beta, box scope over disabled and dark boxes, beta's drop
      checked again under the lock, schema `follows` in scope, `beta_status` by scope; docs;
      tests (`6e3a3d7` and the commit after).
- [ ] Not fixed (054 § 5): `fit_beta`'s builds per beta version, skill writes behind searches,
      the mailbox scan per capture, `box_drop_check`'s cost, split history, tests for beta timers
      and outbox results and several split paths.
- [ ] Decisions (054 § 6).

### Phase 61: promotion requests, seeding beta, the mailbox's cleanup, and the operators' mail (2026-11-06)
At the human's request after 054:
- [x] `promotion_request`: an agent (beta's included) asks; pinned to what beta had; always waits
      for an owner, even in development mode; approved in the Promote view by typing the tenant,
      refused if beta moved (053 § 11).
- [x] `beta_seed`: production's databases (SQLite's online backup into beta's live files, beta's
      own snapshotted first) and, when asked, content; unfocused operators only (053 § 13).
- [x] `beta_mail_clear` and the Beta view's Empty and Delete; the full-mailbox warning stays.
- [x] The operators' mailbox (055): admin@, postmaster@, abuse@ before any box route; the panel's
      Mail view (read, attachments, reply, write, delete); `limits.operator-mail-bytes`.
- [ ] Decisions: seeding personal data against 310 (054 § 6, decision 6); agents and the
      operators' mail, and a richer client (055 § 7); admin@ in 041's list (055 § 6).
- [ ] The Mail and Promote views' new parts tried in a browser.

### Hiatus: leaving (2026-11-27)
Goober is on hiatus (`END.md`). At the human's request, the way out:
- [x] `tools/download.py` (`just download DEST`): every site's static content through the
      operator endpoint and the public site: `source/` as stored, `attachments/`, and `site/` as a
      signed-out visitor gets it, with `_redirects` and a `DOWNLOAD.json` of what was skipped.
      Checked against the demo host (source identical to `storage/content/`). Not downloaded:
      box routes, databases, drafts' rendered pages, pages behind a sign-in, private attachments.
- [x] `tools/key-extract.sh` (`just key-extract SERVER DEST`): the key store (`storage/keys/`,
      system and tenant) over ssh with sudo and tar, none of goober's code, so the host needn't
      run; and the configs around it into `config/` (host.json and deploy/, the Caddyfile, the
      units, the sysctl file, Stalwart's config, credential, and hook token, the SMTP password file); only plain files under `keys/` are unpacked, 0600, and the server's staging copy is
      removed. Checked in a Debian 13 container with its own sshd (a `"storage"` path from
      host.json, a planted symlink refused, a missing store). Not tried with a sudo that asks
      for a password, nor on a real server.
- [x] `tools/teardown.sh` and `tools/server-teardown.sh` (`just teardown SERVER`): removes what
      `server-bootstrap.sh` put on a server (units, users and homes, binary, sysctl, Caddy's
      configuration, and the packages apt's history says the deploys installed). Checked in a
      Debian 13 container with a stand-in `systemctl`: files, users, and packages afterward match
      before the install. **Not yet run against a real server**, and neither tool has a CTest.

### Later, not planned yet
Domain registry (015), configs and rewrites (012), write sets (025),
access patterns and generators (020, 028, 110, 120), sourcing (023),
the upload verb (060), the key vault (064), version approvals (305), deployments,
bundles, working sets (300 to 320), stability (330), quotas (390), and the cluster (400).
Each waits for the human to pull it forward.

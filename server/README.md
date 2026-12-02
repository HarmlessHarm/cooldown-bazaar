# server/

The marketplace's server side. It does **not** run as a separate service: it runs on the shared Uplink backend on Harm's VPS, which grows out of this plugin (Uplink roadmap, Phase 2). Nothing is built yet.

What lives here once Phase 2 starts:

- **Plugin logic** for the backend: matching a booking to a free slot, preventing double booking, expiring stale offers, and folding relayed listings (several witnesses raise trust, the seller's own upload always wins).
- **Data schemas** for the outbox kinds this plugin sends (`listing`, `booking`) and for the inbound market it gets back, as JSON Schema, with examples. Uplink validates each envelope against them.
- **Fixtures** for local runs against the Uplink backend (`docker compose` in the Uplink repo).

Whether this is code the shared backend loads, or a small service of its own next to it, is decided in Uplink Phase 2. Until then, keep the design in [../docs/architecture.md](../docs/architecture.md) and the contract in [../uplink/manifest.json](../uplink/manifest.json).

Rules from Uplink apply: server schema changes go through numbered migrations, and API changes stay backward compatible.

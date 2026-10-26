# ADR 0002: Single recoverable draft instead of a document library

Status: accepted by the product owner on 2026-10-26.

Export always ends in a user-authorized copy outside the app (system "save as" picker or share sheet), so a private in-app library duplicates what the user's file manager already does. Velin keeps exactly one working document:

- The draft (`velin/draft.json` in application support, excluded from backups) records page order, recipes, revisions and review state with original-relative paths. It is written by temporary file + flush + atomic rename after every change. A capture is acknowledged only after the draft referencing its original is durable.
- Launch reconciliation deletes originals not referenced by a successfully loaded draft, interrupted `.part` writes and recreatable caches. An unreadable draft is reported and nothing is deleted.
- Deleting a page keeps its original until the document is discarded or the next launch, so delete can be undone.
- After a successful save/share the user is offered "New document"; discarding is always an explicit confirmation and deletes the document's originals. Exports are not affected.

Consequences: Drift is not used for documents (the dependency remains unchanged); the "cold library startup, 1,000 documents" gate in `quality.md` no longer describes a shipped feature. Revisit with a new ADR if reopening previous documents becomes a requirement.

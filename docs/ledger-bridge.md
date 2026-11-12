# Ledger bridge: beads and ODD documents
<!-- stability: mostly-stable | last-reviewed: 2026-11-12 -->

Gas Town beads and the ODD documents under `odd/` both track work in this
repository. Two ledgers that each claim the same truth drift apart, and the
drift shows up as duplicate status tables, contradictory checkpoints and work
that looks finished in one place and unfinished in the other.

This document fixes one split, so that every question has exactly one
authority:

- Beads are authoritative for execution state.
- ODD documents are authoritative for scope, decisions, acceptance criteria
  and evidence.
- Engram mirrors are copies of ODD documents, not a ledger.

Nothing here changes the ODD content model. The parent roadmap keeps the
specs, the task catalog and the Log; the child documents keep their own
tasks, evidence and Log. Only the ownership of *execution state* moves.

## Authority split

| Question | Authority |
|---|---|
| Is the work open, in progress or closed? Who is assigned, on which branch, who dispatched it? | Beads (Gas Town issues) |
| What must the work do, which decisions are accepted, what proves it done? | ODD documents: `odd/roadmap.md` and `odd/tasks/*.md` |
| Which evidence exists (E#, L#, CP#)? | ODD documents |
| Is there an Engram mirror of an ODD document? | The mirror is a copy of that document. It carries no execution state and is never read as a ledger |

Bead state is a fact about *now*: who is working, where, and until when.
ODD content is a fact about *the work*: what it must satisfy and what has
already been proved. Both are needed, and neither replaces the other.

## Mapping rule: bead to ODD task

Every bead that implements ODD work carries its qualified ODD task ID, in
the bead title or in the bead description, on a line of its own:

```text
ODD: <feature>/<ID>
```

The qualifier is the ODD feature identity that owns the ID. Parent-level
records use `maqui-distribution`; child task and evidence IDs use the child
feature name.

| Bead line | Meaning |
|---|---|
| `ODD: cli-mvp/T9` | The bead implements child task T9 of the `cli-mvp` feature |
| `ODD: cli-mvp/E12` | The bead produces evidence E12 for that feature |
| `ODD: maqui-distribution/F01` | The bead implements the parent feature F01 |
| `ODD: none` | The bead does no ODD work (infrastructure, patrol, tooling hygiene) |

Rules:

- One bead maps to at most one ODD task. A bead that would span two ODD tasks
  is two beads.
- One ODD task may be served by several beads over time: split work, a
  retry, a follow-up that lands on the same acceptance criteria.
- A bead with no ODD work says `ODD: none` explicitly. A missing line is not
  the same as `none`: it means the mapping was never recorded.
- The line is part of the bead, not of the branch name. Renaming or
  re-dispatching a bead does not change the mapping.

## The ODD side

ODD task rows keep their own status words (`planned`, `in_progress`,
`verified`, `blocked`). Those words describe the task as the roadmap
understands it, and they stay. What ODD does not do is duplicate the bead
ledger:

- ODD documents do not grow a bead status table. Open/in-progress/closed,
  assignee, dispatch and branch live in the bead only.
- When a bead closes, the outcome is recorded in the ODD child as an evidence
  entry (E#) that names the bead ID and the branch `gastown/<bead>`. The
  evidence entry is the durable record of what was done; the bead is the
  record of who did it and when.
- Append only. Existing IDs, history and Log entries are preserved; entries
  are added, never renumbered or rewritten.

## Conflict rule

When the bead state and the ODD status disagree, the bead wins for execution
state and ODD wins for scope, acceptance and evidence. Concretely:

- A task the bead has closed is closed, whatever the ODD status word still
  says.
- The scope, the acceptance criteria and the evidence of a task are the ODD
  ones, whatever the bead description claims.
- A disagreement is a documentation defect, not a second decision point. It
  is fixed by updating the ODD side in the same change that closes the bead,
  or by reopening the bead. It is never resolved by picking whichever source
  was read last.

## Mirrors

The parent mirror topic odd/maqui-distribution/roadmap and the child mirror
topics odd/<feature>/tasks store the ODD documents. They mirror the documents,
not the beads: a mirror never carries bead status, and a bead never carries
the document text. Mirrors are refreshed when the ODD document changes, not
when a bead moves.

## Checks

The split is enforced by an offline, deterministic test:
`tests/ledger-bridge.bats` asserts that this document exists, that it states
the authority split, the mapping rule and the conflict rule, that the ODD
documents link here, and that every relative link in this file resolves.

Related ODD documents: the parent [odd/roadmap.md](../odd/roadmap.md) and
the child [odd/tasks/cli-mvp.md](../odd/tasks/cli-mvp.md).

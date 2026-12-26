# Spec BUG-API-FAILED-GENERATION-LEFTOVERS

## Approach
`JpaReportService.generate` first prepares everything beside the old state, then stores the row, and only then touches what belongs to older reports. A failure before that point removes only what this call created. The existing order of the transaction stays; main risk is a step that still runs too early.

## Decisions
- D1 The history of the previous report is copied, not moved, and stays there also after success: it is small, and the previous report is the source again when the new one is deleted. Rejected: move and put back on failure, because a crash in between still loses it.
- D2 The previous report is switched off before `saveAndFlush`, so that one flush writes all rows; the link and the folders follow after it. Rejected: `afterCommit` callbacks, because after the flush only the commit itself can fail.
- D3 `generate` and `uploadReport` store through one private method. Both had the same order of trim, link and save.

## Design
- Temporary history: `<reports>/history/<uuid>/history`, as today, created inside the `try`, removed in the `finally`.
- Storing: trim rows, switch off the previous report, `saveAndFlush`, then map the link and delete the folders of the trimmed rows.
- Not stored: the `finally` of `generate` deletes the new report folder.
- The results are deleted last, only after success.

## Steps
1. Copy the history; include the write of `executor.json` in the `try` (S1, S2).
2. Shared store method with the order above (S1, S3).
3. Delete the new folder when nothing was stored (S2).
4. Service tests: failure in the executor file, the generator, the trim and the save; success (S1-S3).

## Not doing
- A failure of the commit after a successful flush: rare, and it needs callbacks.
- The folder that a failed upload leaves behind: another way in, its own task.

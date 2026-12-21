# Changelog

## 0.3.0 - 2026-12-21

Multi-instance, safe ids, exact serialization, reentrant walk.

Added
- `Tree_New`, `Tree_Use`, `Tree_Current`, `Tree_Free`: up to 8 independent trees.
  Switching copies the state (O(capacity)) and rebuilds the loaded name index.
- Generational handles: the public id is `(generation - 1) * 2^22 + slot`. A removed
  slot gets a new generation, so a stale id is rejected forever (`$TREE_E_NODE`).
- `Tree_Example.au3` (five self-checking examples) and `Tree_Bench.au3`.
- `README.md`, `LICENSE`, `CHANGELOG.md`.

Changed
- `Tree_SetName` reports the owner of a taken name as a handle in `@extended`.
- `Tree_Info("root")` and every function returning an id now return a handle.
- `Tree_Walk` snapshots the visit order before the first callback: a callback may now
  call `Tree_Remove`, `Tree_Move`, `Tree_Rebuild`... (removed nodes are skipped).
- `Tree_Export` escapes `\`, tab, CR and LF; `Tree_Import` restores them (exact round
  trip for strings; numbers still come back as strings).
- `Tree_Info("cells")` counts the scratch stack too.
- `Tree_Remove` mode 1 documents that promoted children are appended to the end of the
  grandparent's list.

Fixed
- `Tree_Children` and `Tree_PathTo` crashed on a fresh (uninitialized) ByRef variable:
  `ReDim` on a non-array is fatal in AutoIt; they now assign a new array.

Removed
- Nothing.

## 0.2.0 - 2026-11-12

- Documented release: flat-array tree, lazy name index, preorder index, walk, validate,
  export/import, measured design notes.

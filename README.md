# Tree UDF

A tree of named nodes for AutoIt, in pure AutoIt: no object, no DLL, no COM, no
registry. Every relation is a flat integer array indexed by node id, so a parent,
a child or a sibling costs one array read.

    #include "Tree.au3"
    Tree_Create("root")
    Local $id = Tree_Add(Tree_Root(), "payload", "enfant")
    Tree_Find("enfant")   ; == $id
    Tree_Export("arbre.txt")
    Tree_Import("arbre.txt")

## Features

- Arbitrary trees: add children to any node, add a whole `home\carol\docs` path in one call.
- O(1) relations: parent, first child, next sibling, child count, depth, subtree range.
- Up to 8 independent instances (`Tree_New` / `Tree_Use` / `Tree_Current` / `Tree_Free`).
- Generational ids: a stored id never resolves to a recycled node (`$TREE_E_NODE` forever).
- Three removal modes: leaf only, promote the children, or delete the whole subtree.
- Move a subtree anywhere (a move that would create a cycle is refused).
- Name index (Map) invalidated lazily, verified on lookup, rebuilt in one pass.
- Derived preorder index with explicit `Tree_Rebuild()`.
- Walk with a callback that MAY mutate the tree (visit order snapshotted first).
- Full structural check (`Tree_Validate`), text export / import (exact for strings).
- Errors through `@error` (`$TREE_E_*`) and `@extended`, never a dialog.

## Requirements

AutoIt 3.3.18 or later. Nothing else.

## Install

Copy `Tree.au3` next to your script (or in an Include folder) and `#include` it.

## API

| Group | Functions |
| --- | --- |
| Life | `Tree_Create`, `Tree_New`, `Tree_Use`, `Tree_Current`, `Tree_Free`, `Tree_Root`, `Tree_Count`, `Tree_Capacity` |
| Nodes | `Tree_Add`, `Tree_AddPath`, `Tree_SetData`, `Tree_GetData`, `Tree_SetName`, `Tree_Name`, `Tree_Remove`, `Tree_Move` |
| Relations | `Tree_Parent`, `Tree_Depth`, `Tree_NChildren`, `Tree_Children`, `Tree_FirstChild`, `Tree_NextSibling`, `Tree_IsAncestor`, `Tree_PathTo`, `Tree_SubtreeSize` |
| Index | `Tree_Find`, `Tree_IsClean`, `Tree_Rebuild`, `Tree_NameStale`, `Tree_CompactNames`, `Tree_UseNameIndex`, `Tree_Info` |
| Traversal | `Tree_Walk` |
| Check / IO | `Tree_Validate`, `Tree_Export`, `Tree_Import` |

The full header of each function is in `Tree.au3`.

## Notes

- One tree instance is global per script; use instances to hold several trees.
- Ids are handles: keep them as long as the node lives, a dead one is safely rejected.
- Export/import preserves strings exactly (tab, CR and LF are escaped); numbers
  come back as their string form.

## Files

| File | Role |
| --- | --- |
| `Tree.au3` | the UDF |
| `Tree_Test.au3` | model-based test (3000 random operations against a reference model) |
| `Tree_Example.au3` | five worked examples, each self-checking |
| `Tree_Bench.au3` | the measurements quoted in the UDF header |

Run any of them with `AutoIt3.exe <file>`; the tests exit with the number of failures.

## License

MIT - Copyright (c) 2026 Numeric1. See `LICENSE`.

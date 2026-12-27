# Diagrams: Excalidraw

Every diagram a stage asks for is a file `<task-dir>/diagrams/<stage>-<name>.excalidraw`, linked from its `aad:` section: `[Order states](diagrams/06-states.excalidraw)`. The user can open and edit it; agents read it as text.

1. **Read before changing.** `bash $AAD/diagram.sh text <file>` lists shapes and arrows. The user may have edited the file: take their changes over, never overwrite them unread.
2. **Build** from a short description in a temporary file: `bash $AAD/diagram.sh new <description.json> <file>`. It places boxes on a grid (`col`, `row` from 0) and refuses two nodes in one cell or an arrow through a third node: then move a node. Do not write Excalidraw JSON by hand.
3. **Show** it with the stage: `bash $AAD/diagram.sh view <scratch>/diagrams.html <files>`, then `open` the page (`show.sh` in step 2 of `SKILL.md` does it, or opens the installed ExcalidrawZ app, where the user can edit; needs the internet for the Excalidraw library; the diagrams stay on this computer). To edit: excalidraw.com -> Open, and save over the same file, or the VS Code extension `pomdtr.excalidraw-editor`. Look at the page yourself first.

```json
{"title": "Order states",
 "nodes": [{"id": "new", "text": "Created", "kind": "start", "col": 0, "row": 0},
           {"id": "ok", "text": "Payment passed?", "kind": "choice", "col": 1, "row": 0},
           {"id": "paid", "text": "Paid", "col": 2, "row": 0}],
 "edges": [{"from": "new", "to": "ok", "text": "pays"}, {"from": "ok", "to": "paid", "text": "yes"}]}
```
```json
{"type": "sequence", "title": "Payment",
 "participants": [{"id": "api", "text": "API"}, {"id": "bank", "text": "Bank", "kind": "external"}],
 "messages": [{"from": "api", "to": "bank", "text": "charge $100"}, {"from": "bank", "to": "api", "text": "no answer in 10 s", "dashed": true}]}
```
`kind`: `box` (default), `start`, `choice`, `store`, `external`, `new`, `changed`, `error`, `note`. `dashed`: an answer or an asynchronous step.

- One diagram, one question, at most about 12 nodes; more: split it. Real names from `domain.md`, every arrow says what goes over it, failures are drawn too.
- Text and diagram agree. Fields of a data model go into the box or a table beside it.
- An extra diagram is worth it with more than 3 states or when several services talk to each other. Otherwise a sentence or a table is better.
- `diagrams:` in `stages.md` is `excalidraw`. Older tasks without that field may keep their Mermaid blocks; diagrams made from now on are Excalidraw.
- Diagrams in the project's own documentation follow the project's convention; none: Excalidraw in the project's docs folder.

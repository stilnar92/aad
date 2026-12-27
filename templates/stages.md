# Этапы: {{ID}}

mode: Standard
flow: {{new | existing | bugfix | refactor | hotfix | spike}}
profile: {{имя файла из profiles/ без .md, или none; подсказывает profile.sh}}
ui: {{yes | no}}
research: {{project | task | none: причина}}
advisers: {{codex, agy, opencode: кому можно показывать код, без ведущего агента; или none: причина}}
diagrams: excalidraw
confirmed: {{слова пользователя, дата}}
question: {{spike: вопрос и лимит времени; иначе -}}
docs-due: {{hotfix: ГГГГ-ММ-ДД, не позже чем через день; иначе -}}

Статус: `pending`, `done` или `skipped`. Для `skipped` нужны слова пользователя и дата ГГГГ-ММ-ДД.

| Этап | Статус | Файл | Пропуск одобрен пользователем (его слова, дата) |
|---|---|---|---|
| 01 | pending | stages.md | |
| 02 | pending | context.md | |
| 03 | pending | event-storming.md | |
| 04 | pending | domain.md | |
| 05 | pending | decisions.md | |
| 06 | pending | behaviour.md | |
| 07 | pending | ui.md | |
| 08 | pending | design.md | |
| 09 | pending | spec.md | |
| 10 | pending | readiness.md | |

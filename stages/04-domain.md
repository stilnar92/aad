# 04 Domain -> domain.md

Load `mattpocock-skills:domain-modeling`. Update the project's `CONTEXT.md` or ADRs only if it already keeps them or the user agrees.

- `aad:terms`: term, meaning, words to avoid. One word per concept.
- `aad:rules`: `R-01`... business rules and invariants, each with its source (user, code, document).
- `aad:examples`: Example Mapping. Each rule gets at least one normal and one negative or boundary example with concrete values. Unclear example -> new hot spot.
- `aad:model`: ERD, or a context map when several contexts are involved.

Compare what the user says with what the code does and raise contradictions. Do not apply DDD patterns mechanically: a read-only screen may need only a read model.

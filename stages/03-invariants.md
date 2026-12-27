# 03 Invariants -> invariants.md (flow `refactor`)

A refactoring, upgrade or migration is right when nobody outside notices it. Write down what "nobody notices" means. Copy `templates/invariants.md`.

1. **Find who depends on the code**: callers, public API, events, database, files, command-line output, reports, other repos. Take behaviour from the code and its runs, not from its documentation.
2. **`aad:invariants`**: `I-01 | what stays the same | how it is observed | test or gap`. Observable from outside, with concrete input and output. Include errors, order, rounding, dates and empty values, and speed where it matters (a number and how it is measured).
3. For every invariant find the test that would fail if it broke. Run it. None: write `gap`; the first task of the run closes it.
4. **`aad:allowed`**: what changes on purpose. Everything not listed there must stay.
5. **Known bugs that stay.** Do not fix them here: somebody may rely on them. Offer a separate `bugfix`.

Upgrades: read the changelog of every version in between and turn each breaking change that touches this code into an invariant.

If the user wants different behaviour as well, split it: `refactor` first, then `existing`. New or changed screens do not belong here.

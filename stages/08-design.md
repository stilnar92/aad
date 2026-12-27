# 08 Design -> design.md

Load `mattpocock-skills:codebase-design`. Prefer existing solutions and the smallest sufficient change. With `ui: yes` start from the approved screens in `ui.md`.

**Advisers.** Start all of them before you write the choice (`references/advisers.md`).

**Flows.** `refactor`: of the diagrams only `aad:c4`; the sequence and data flow stay as they are. `bugfix` and `hotfix` (Critical only): no diagrams, `aad:alternatives` links to `aad:fix` in `diagnosis.md`; in a hotfix also no stress round, and the seams are agreed on the final page of stage 10.

- `aad:c4`: containers/components, TO-BE; mark what is new or changed.
- `aad:sequence`: sequence diagram of the main scenario including its main failure.
- `aad:dataflow`: data flow, with validation and storage.
- **Screens and contract** (`ui: yes`), under its own heading: table `S-.. and state | endpoint or source | fields it shows or sends | exists?`. A field that nothing provides is marked `MISSING` and goes into the contract or off the screen. No `MISSING` may remain when the stage is shown for approval.
- `aad:alternatives`: the choice from `research.md`, if there is one; options considered, why this one, how reversible it is.
- `aad:seams`: where the tests go: the public interfaces to test at, as few and as high as possible. **Get the user's agreement here**: TDD needs it and nobody can give it during the run.
- `aad:threats` (Critical): assets and trust boundaries, then a table `TH-01 | threat | mitigation | check`. The run proves each one. For money also balance, limits, idempotency, concurrency, authorization on the server. For concurrent state (payments, locks, retries) list the orderings that would break it.

**Coupling**, only when modules or services are added or their boundaries move. For each link between modules: how much one must know about the other (contract only, shared model, internals), how far apart they are (same module, package, service, team), how often the business changes that part. Close knowledge over a long distance in a part that changes often is a problem: move the pieces together or narrow the contract. Stable parts may stay as they are.

**Stress round** (Standard and Critical), under its own heading "Stress round" after the sections above: put the design through a load spike, a partial outage of each dependency, a hostile user and a regulator or auditor. Table `stressor | what breaks | outcome`. Every break becomes a requirement (carry it into the criteria of `spec.md`) or a trade-off the user accepts in their own words. "Nothing breaks" needs a reason.

Check library facts in current documentation. Architectural choices that are hard to reverse go back to the user.

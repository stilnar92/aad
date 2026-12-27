# 05 Interview -> decisions.md

Load `mattpocock-skills:grilling` and run it over every hot spot, assumption and open branch.

- One question at a time, most blocking first, each with your recommended answer. Look facts up; ask only for decisions.
- Before a hard question explain the context and consequences briefly. If the user is not ready, explain differently or let them defer or delegate.
- **Cheap or expensive.** Easy to undo (names, equal libraries, internal structure): decide it yourself, write it as `delegated`. Hard to undo (data schema, permissions, public contract, provider, money, personal data, a new service) or unclear: the user decides, on a card: what we decide in one sentence; why now, in plain words; table `option | what we get | what it costs | how to undo`; what breaks if we are wrong; your recommendation and what it gives up; unfamiliar terms explained through what the user knows.
- A question that only an experiment can answer (is it possible, which way is faster) -> `stages/research.md`, mode `task`. Do not argue about what can be measured.
- Real architecture choice with trade-offs -> `/find-solution`, then bring the result to the user.
- Never answer for the user. Silence is not a decision.
- Do not ask what `KNOWLEDGE.md` already answers. Save every answer that will matter again there.
- Always cover: finish line, what agents may decide alone, what they must not touch, what happens on failure, how the user will judge the result.

`<!-- aad:decisions -->`: table `D-01 | question | status | decision or default | reason | decided by`. Status: `decided`, `delegated`, `deferred` (needs a default and goes to Unknowns in the spec; in Fast, which has no Unknowns, the default stays here). Every `H-..` id must appear here.

Finish when the user confirms the shared understanding.

After the OK, if the session is already long, offer to go on in a new one: `/aad spec <task-dir>` continues from the files.

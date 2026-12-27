# Prompts for the gate

## Fresh executor
> You will implement the task in `<task-dir>` in the repo `<repo>`, alone; nobody can answer questions. Do not implement or change anything now. Read `spec.md`, the files it links and the relevant code; read `.excalidraw` files with `bash ~/.claude/skills/aad/diagram.sh text <file>`. Report:
> 1. **Blocking questions**: without an answer you would stop or could build the wrong thing.
> 2. **Guesses**: places where you would choose silently, and what you would choose.
> 3. **Contradictions** between the files, or between the document and the code. Quote both sides.
> 4. **Criteria you could not verify** as written.
> 5. **Irreversible actions** whose exact target, condition or backup is not defined. These are always blocking.
> 6. **First step** you would take for each task.
> Say so if a list is empty. Do not invent problems.

## Document reviewer (`review.sh`)
> Review the specification in `@TASK@/spec.md` with the files it links, against the code. Agents will implement it with no human available. Find: missing cases and failure paths, contradictions, criteria that would pass on a wrong implementation, false statements about the code, diagrams that disagree with the text or code, unsafe permissions. For each finding: severity (blocking / important / minor), evidence with file and quote, consequence. Do not change files. Ignore style. Say so if you find nothing.

## Code reviewer (`review.sh`)
> Review the change in `@DIFF@` (`git diff <base>..@COMMIT@`; the final code is in the current directory) against `@TASK@/spec.md`. Report separately: (a) Spec: missing, wrong or unrequested behaviour, quote the line; (b) Standards: correctness, security, maintainability, repo conventions. Look closely at changed tests: were they weakened or made tautological? If `@TASK@/domain.md` exists, compare new names in code, API and database with its terms: report words it says to avoid and two names for one concept. Compare the documents in `aad:docs` of the spec with the code: report missing updates, statements that are no longer true, and other documents this change makes wrong. For each finding: severity, file and line, how to reproduce. Do not change files. Ignore preferences. Say so if you find nothing.

## Running the reviewers
`bash $AAD/review.sh <reviewer> <repo> <commit> <prompt-file> <output-file> <task-dir> [<base>]`

Give `<base>` for code and security reviews: the script then writes the diff to `@DIFF@`, because some reviewers cannot run git. `@TASK@`, `@DIFF@` and `@COMMIT@` are filled in by the script; replace `<base>` in the prompt yourself. `SETUP.md` and `KNOWLEDGE.md` are copied into `@TASK@`; beside each diagram the script puts a `.txt` with its content. Start the reviewers in parallel in the background. Exit 3 means "not performed": record the reason and go on.

## Security reviewer (Critical, during the run)
> Security review of the change in `@DIFF@` (`git diff <base>..@COMMIT@`) against the threats `TH-..` in `@TASK@/design.md`. For every threat: is the mitigation really in the code, on the server side, and is there a test that fails without it? Then look for what the threat list missed: authorization, input validation, injection, secrets, logging of personal data, races and repeated requests, money rounding and limits, new dependencies. For each finding: severity, file and line, how to exploit it, how to fix it. Do not change files. Say so if you find nothing.

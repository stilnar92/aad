# 03 Diagnosis -> diagnosis.md (flows `bugfix`, `hotfix`)

Find the cause before deciding on a fix. Load `mattpocock-skills:diagnosing-bugs`. Copy `templates/diagnosis.md`.

1. **Symptom.** What happens, what should happen, since when, who is affected. Quote the error. If the expected behaviour is not agreed anywhere, it is a missing decision, not a bug: ask the user.
2. **Reproduce** on a named commit with one command or exact steps. Unstable: run it many times and write the rate ("7 of 100"); the fix must be measured the same way. Keep the script in `<task-dir>/repro/`. It is throwaway and not the regression test: the run writes that one and sees it fail first.
   `bugfix`, not Fast: now start all advisers (`references/advisers.md`), without telling them your hypothesis.
3. **Hypotheses** `HY-01 ...`: at least 2, each with what would disprove it. Test the cheapest one that rules out the most. Several stay plausible: `/find-solution`. Look at what changed (`git log`, `git bisect`, releases, configuration, data) before reading everything.
4. **Cause.** Proven means: remove the cause and the symptom goes, put it back and it returns; or a traced path with concrete input. "The error went away" proves nothing. Then look for the same mistake elsewhere.
5. **Fix options**: at least the smallest one, and one that removes the whole class of the problem if it exists. Say honestly when an option hides only the symptom. Agree with the user where the regression test goes (`hotfix`: on the final page).

Debugging edits (logs, forced errors) go in a scratch worktree and are thrown away. Never experiment on production or with real personal data; reading its logs needs the user's OK.

**`bugfix`**: `reproduced: yes` and `cause: proven`, or the stage does not pass. After a fair attempt without a reproduction do not guess a fix. Offer the user: switch to `spike`, or a separate `existing` task that adds the missing logging.

**`hotfix`**: time matters. Stop as soon as you know what will stop the damage. `cause: unknown` is allowed if `aad:cause` holds the best evidence and says why the fix helps anyway. The proof is then owed in `postmortem.md`.

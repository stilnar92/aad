# 06 Behaviour -> behaviour.md

- `aad:flow`: user flow (or caller flow for an API/CLI).
- `aad:states`: state diagram with loading, empty, error, retry and terminal states that apply.
- `aad:errors`: table `situation | what the user or caller sees | what the system does`. Keep business rejections and technical failures apart. Cover repeats, concurrency, timeouts, missing data and no access.

If the state model or the screen cannot be judged on paper, build a throwaway one with `mattpocock-skills:prototype`, let the user try it, record the answer. Several ways to build it: `stages/research.md`.

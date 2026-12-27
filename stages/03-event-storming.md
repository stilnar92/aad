# 03 Event Storming -> event-storming.md

This is a conversation. The user is the domain expert; you prepare and facilitate.

1. Draft the board from the request and `context.md`. Mark every item you inferred with `?`.
2. Walk through it in time order, a few items at a time: what happens before, after, and what if it does not happen? Challenge vague words (`mattpocock-skills:domain-modeling`).
3. For every command name all outcomes: success, business rejection, technical failure. For every technical failure also say whether it is retried (how many times, is a repeat safe) and who acts next: the system, the user or support. Unknown -> hot spot.
4. Put every unanswered question on the board as a hot spot. Do not answer it yourself.

Sections: `aad:events` (past tense, business facts, not UI clicks), `aad:commands`, `aad:actors`, `aad:policies` (`when X do Y`, with outcomes), `aad:external`, `aad:hotspots` (`H-01`...), `aad:board` (flowchart left to right: actor -> command -> event -> policy, styled orange events, blue commands, yellow actors, purple policies, pink external, red hot spots), `aad:confirmed` (what the user said when confirming the board).

If a section is truly empty, write "none" and why.

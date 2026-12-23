# Knowledge base

`docs/` holds what the code cannot tell you: client rulings, business rules, and why
things are the way they are. `docs/README.md` says what goes where and in what
format. Read it before you add or change anything in `docs/`.

## Keep it current

- When the user states a business rule, passes on a client ruling, or corrects you on
  one, write a decision file in `docs/decisions/` straight away. Then update the area
  page so it states the new truth. Do not wait for the commit: a long session is
  compacted and loses early detail.
- Before you work in an area, read its page. If your change makes anything in it
  false, fix the page in the same change.
- If a planned change contradicts a recorded rule or decision, and the user has not
  already said the rule changed, ask before you implement. Ask once, while planning,
  at most three questions. Record each answer as a decision.
- Record only what a new developer who reads only the code could plausibly get
  wrong, or undo. Bug fixes, refactors, styling and dependency bumps need no update.
- Edit pages in place so they state the present. Never add dated notes: history
  lives in `docs/decisions/`.
- The files go with the next commit. Keep your own work in progress in
  `CLAUDE.local.md`, which is never committed.

## Areas

One line per area: its page, what it covers, and the code it applies to.

- `docs/areas/installer.md`: what the installer writes, in what order, and what breaks it. Code: `install.sh`
- `docs/areas/telemetry-data.md`: what is sent, with which attributes, and where it lands. Code: the `env` block and the `claude()` wrapper in `install.sh`

## Also here

- `docs/domain/overview.md`: the business, in the client's terms
- `docs/domain/people.md`: who decides what, and who to ask
- `docs/domain/glossary.md`: client terms and what they map to in the code
- `docs/open-questions.md`: what is still unanswered, and who must answer it

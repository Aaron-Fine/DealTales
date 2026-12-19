# Delivery plan

Created 2026-12-18 · Proposed milestones · No implementation complete

The first experiment tests whether watching characters play teaches a useful idea. The MVP tests whether someone can learn and play a full game of Hearts without an external rulebook. Version labels below are targets.

## v0.1.0 • One teaching trick

Use the [sixteen-card fixture](teaching.md) and [POC acceptance checks](requirements.md). Build in this order.

- [ ] Follow the [tooling bootstrap](tooling.md). Pin a compatible Godot release and exact Card3D, Dialogic and GdUnit4 revisions. Record install steps, licenses and desktop target. From a clean checkout, export a table that highlights one card during a spoken line. Test focus handoff before building more.
- [ ] Establish the CLI recipes, explicit Godot warning coverage and GDScript Toolkit checks. Run [V01–V03](verification.md#toolchain-checks) in CI without MCP.
- [ ] Attach one [typed Hearts ruleset](rules.md) to the fixture. Validate and snapshot its ID, revision and two point values. Keep follow-suit and winner logic fixed.
- [ ] Implement the fixed mid-hand state, follow-suit validation, winner and penalties in typed GDScript. Exercise both learner choices and illegal input headlessly.
- [ ] Share one [teaching resource](teaching.md) between the example and tests. Use ordered strategy rules that return the chosen card and reason together.
- [ ] Synchronize Dialogic lines with Card3D highlights. Let the learner advance each explanation before the card moves.
- [ ] Provide readable card names, playability and restriction text, with keyboard selection and visible focus.
- [ ] Resolve one trick, show the score delta and play the appropriate reaction. Restart from the fixture. Test rapid clicks, skipped lines and stale animation callbacks in the export.
- [ ] Capture a read-only observation and rendered evidence for both paths. Complete V04–V05 without MCP.
- [ ] Observe a new learner. Can they explain why the king took points and why James could discard? Record confusion and revise the scene.

**Exit** — P01–P09, R01–R04 and V01–V05 pass. Record P10 separately if attempted. If either add-on needs a fork, document the failure and reassess that dependency before expanding scope.

No deck generator, full match, persistent saves, branching, teacher queries, mid-hand reveal control, LLM or native build in this experiment.

Use the [reference register](provenance.md#hearts-reference-register) for follow-up design work. Keep the five interaction techniques and a single ruleset. Defer variant selection.

## v0.2.0 • Playable Hearts

- [ ] Extend the typed resource to one complete four-player variant with source links and original wording. Settle first-trick exceptions, moon scoring and ties before coding edge cases.
- [ ] Add deterministic deals, passing left/right/across/hold, the opening 2♣, hearts breaking, thirteen tricks, scoring, moon adjustment and a match ending at 100 under the chosen tie rule.
- [ ] Play complete matches against three legal bots. Select open or concealed play before dealing. Preserve ordinary decisions when changing presentation.
- [ ] Run the full-deal checks in [verification](verification.md) and retain reproducible failing deals.

**Exit** — A desktop player can complete a match in either mode. The UI and headless runner agree on scores.

## v0.3.0 • Teaching MVP

- [ ] Generate the active rules reference from the session snapshot with examples, timely explanations, legal highlights and optional commentary. Cover passing, following suit, trick winners, penalties, breaking hearts, moon scoring and match results.
- [ ] Differentiate casual, positional and card-tracking strategies. Teach voids, preserving low cards and queen protection as opportunities arise. Suppress repetitive commentary.
- [ ] Keep the initial deal and accepted plays locally. Show the previous trick with its winner and penalties without changing current play. Document the chosen variant and independent seat profiles.
- [ ] Deliver factual reactions to the queen, a moon shot and a lead change. Gate stronger judgments on evidence. Persist the resolved rules and version metadata. Resume at stable decisions without replaying rewards.
- [ ] Add seeded invariant runs, reviewed screenshot baselines and failing-scenario artifacts. Keep complexity reports advisory.
- [ ] Verify the [MVP requirements](requirements.md) and watch a learner play a fresh deal without external instructions.

**Exit** — All MVP checks pass in a packaged desktop build. Document remaining issues and whether learners can explain a legal restriction and apply a tactic on a new deal.

## After the MVP

Defer alternative presets, house-rule comparisons and variant menus until after the MVP. Try Cassino first to challenge single-card actions. Use Cribbage and Gin Rummy to test scoring and meld abstractions later. Revisit branches, deeper comparison and adaptive teachers only with a demonstrated need. See [the Rust decision](architecture.md) for performance escalation.

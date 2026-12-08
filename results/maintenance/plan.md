# Decision before the run

Use the current generator and handwritten YAML on the same Harbor rental.
Start at b00f1c4. Apply each release to the previous repaired state. Use
temporary copies and the same Rails code, business checks and PostgreSQL
configuration for each strategy. Keep the generator unchanged.

1. Waive one late day on returns more than 30 days late. Active checkouts should stay unchanged.
2. Itemize Harbor's tax inside the existing price.
3. Route Harbor to the modern payment provider.
4. Record a price disclosure event at Harbor.
5. Move Harbor's insurer response under a policy key, preserving the reference.
6. End Harbor's insurance requirement. Remove its obsolete policy.

Check the original snapshot against the new requirements before repair.
Run the real drift check and distinguish stale output, blocked generation and
clean output. Count setup files touched per release and inserted plus deleted
lines, including recipe edits and obsolete file removal. Report machine output
separately. Exclude common app changes and common assertions from both arms.
Do not translate line counts into developer time. Check exact bytes again
after regeneration, load both sets with Rails, and run the full suites at the end.

Two extra probes must keep the decision honest. Suppress the payment and
attempt a real write. It must fail without changing the output. Reorder two
independent checkouts without changing their meaning. Count changed files.

Prefer generation for this case if it needs fewer handwritten file edits,
keeps unrelated changes quiet and rejects the missing payment. Require
repeatable output and green consumer tests. Withhold a broad rollout if
routine refresh needs manual deletion or reordering rewrites unrelated data.
Report unexpected outcomes and failed runs. Do not drop difficult releases.

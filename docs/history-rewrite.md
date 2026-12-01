# History Rewrite of 2026-12-01 (020)

The repository was published as a new public GitHub repository on 2026-12-01 (feature `020-github-ci-checks`,
research D13). Before that, every commit carried the owner's personal e-mail address as author and committer, and
GitHub keeps pull request refs (`refs/pull/*`) of a repository forever, so a rewrite pushed to the same repository
would have left the old commits fetchable. The history was therefore rewritten and pushed to a new repository:

1. A mirror clone of the private repository in `.dev/publish/` (not kept in the repository); `refs/pull/*` removed.
2. `git filter-repo --mailmap`: every author and committer address became the owner's GitHub noreply address; names,
   dates, messages and contents are unchanged. `git filter-repo` also rewrote abbreviated SHAs inside commit
   messages.
3. `git filter-repo --replace-text`: one line of `scripts/test_check_report.sh` in one commit (`198f65d`, now
   `ec81b18`), where the audit test had planted a fake password as a literal (research "Trial"); the test builds it
   at run time since.
4. The old repository was renamed `fin_chart-archive` and stays private; the new public `fin_chart` received
   `develop`, `main` and `020-github-ci-checks`. Local clones were switched to it; new commits use the noreply
   address, and GitHub refuses pushes that expose the personal address.

Every branch head has the same tree as before; 165 commits before and after; one commit has a different tree (step 3).

## Audits (`scripts/publish_audit.sh`)

| When | Scope | Result |
| --- | --- | --- |
| Before the rewrite (preview) | the private repository, every ref | the owner's personal address as author or committer (322 times); nothing else |
| The rewritten mirror, first attempt | every ref of the mirror | the audit test's own planted password literal (step 3) |
| The rewritten mirror | every ref of the mirror | nothing found: 165 commits, 1260 blobs |
| The public repository (A4, SC-007) | a mirror of every ref GitHub serves | nothing found: 165 commits, 1260 blobs; no `refs/pull` |

## Commit SHAs cited in `docs/` and `specs/`

Documents keep the SHAs they were written with (history is not edited). This table maps every SHA they cite to the
commit of the published history (from `filter-repo/commit-map`).

| Cited (old) | Published (new) | Subject |
| --- | --- | --- |
| `04596e3` | `54752b1` | Merge branch '011-fibonacci-text-drawings' into develop |
| `0773b87` | `5a3f221` | Merge branch '006-reply-language-guards' into develop |
| `0d46069` | `003e125` | Merge branch '012-mvrv-zscore' into develop |
| `1125c86` | `9ea869f` | docs: add response language rules to CLAUDE.md |
| `15c9301` | `fe54520` | feat(018): Bybit, Hyperliquid and Coinbase markets (foundation and US1 |
| `198f65d` | `ec81b18` | feat(020): audit before publishing and branch protection scripts |
| `278f36b` | `4ab537b` | Merge branch 'develop' |
| `29a0725` | `6acc29b` | feat(014): integration tests on the emulator, merge hook, web groups ( |
| `2bc4a65` | `9d35072` | Merge branch 'develop' |
| `2c0aaed` | `2d08b1c` | feat(guardrails): reply-language reminder and Stop hook check (004 US1 |
| `2d45d0d` | `6c32ec8` | Merge branch 'develop' into main |
| `2fc57e1` | `1e878b2` | Merge branch 'feature/new-analyze-feature' into develop |
| `30b7f5b` | `1b581df` | docs(004): specification for development guardrails |
| `30fd762` | `e661160` | Merge branch '018-more-market-sources' into develop |
| `34709a5` | `d442cef` | Merge branch 'develop' into main |
| `354c503` | `722bd79` | feat(i18n): UI text from AppStrings, Dart-aware language scan (003 US1 |
| `3615957` | `ab495b3` | Merge branch 'develop' into main |
| `38a5b57` | `12c2a2b` | build(005): add the android platform folder |
| `3931c2f` | `fd21dc8` | Merge branch '003-i18n-language-setting' into develop |
| `3f71fcd` | `bee1174` | chore: run full check in git pre-commit hook and expand CLAUDE.md |
| `405f788` | `fbde22a` | docs(guardrails): write the three working conventions into CLAUDE.md ( |
| `44f7875` | `75591e4` | docs(005): spec, plan, design documents and tasks for live updates |
| `45c1efa` | `18db55b` | docs(010): spec, plan and tasks for the Dart edit order guard |
| `4a813f1` | `f19f8f6` | feat(020): local results recorded by tree, reported on push, verified  |
| `4c20028` | `454d0ff` | feat(011): Fibonacci retracements and text notes |
| `5184a93` | `4baaf56` | feat(012): MVRV Z-Score for other assets (Phase 5) |
| `55dd20e` | `b0f32de` | Merge branch 'develop' into 014-integration-tests |
| `58d31d8` | `897d0bc` | Merge branch '010-dart-edit-order-guard' into develop |
| `59db56c` | `49fd839` | feat(009): chart drawings and price alerts |
| `5f8de9f` | `7605ab7` | docs(011): spec, plan and tasks for Fibonacci retracement and text not |
| `623d6ab` | `64ce8d4` | fix(020): Flutter on PATH through GITHUB_PATH; record the first GitHub |
| `65c7c8b` | `a0fb3a0` | Merge branch '009-chart-drawings-alerts' into develop |
| `671882a` | `6e398f8` | feat(guardrails): assertion change report in the full check (004 US2) |
| `69bbca7` | `d9de662` | feat(i18n): remove the language check allow list (003 US3) |
| `6e7fa7d` | `fcf9243` | docs(013): spec for drawing colour and size (paused before planning) |
| `6f05645` | `1807647` | Merge branch 'develop' |
| `73c0730` | `ac34c7b` | feat(006): reply-language guardrails beyond the final reply, lock file |
| `7643e7a` | `f074004` | feat: add volume delta / CVD sub-chart and reorderable chart panes |
| `7b64217` | `d09485a` | feat(005): live candle and watchlist updates, reconnect, empty chart a |
| `82b24e7` | `2eb283c` | feat(008): watchlist change percentage, sorting and groups |
| `877ae07` | `8da1610` | Merge branch 'develop' into main |
| `888cf78` | `db4f2a4` | chore: require a session-log note before merging into develop |
| `9484f02` | `886f77e` | Merge branch 'develop' into main |
| `94cf84f` | `be4e324` | docs(009): spec, plan and tasks for chart drawings and price alerts |
| `98e6b34` | `bc5c71c` | Merge branch 'develop' into main |
| `9be6389` | `20565d4` | Merge branch 'develop' |
| `a009624` | `f0b4a58` | feat(007): indicator settings and visible range per symbol / interval |
| `a0c6317` | `d6ddeac` | docs: amend constitution to v2.0.0 (Testability First: automated verif |
| `a3bad0c` | `5bc4dd9` | test(018): SC-004 timing for a watchlist mixed over six markets |
| `a67a02e` | `6a61970` | chore(guardrails): install the new hooks into the .claude mirror (004  |
| `aa6cb25` | `9bc1d3b` | feat(012): MVRV Z-Score on every interval (Phase 4) |
| `afe4548` | `f478425` | docs: add design docs for volume delta / CVD and pane order |
| `b1c372c` | `a68198a` | feat(018): the same pair on several markets is several entries (US2) |
| `b8eccd4` | `4c6fc27` | feat: add Bollinger Bands on the price chart |
| `c01d66b` | `ec88f87` | Merge branch 'develop' |
| `c1a1b4c` | `526399e` | feat(018): indicators, drawings and alerts on every source (US3) |
| `c68afd5` | `388f066` | chore: fast-forward develop to main after merging into main |
| `cbe6ae9` | `bca6010` | docs(015): tasks and /speckit-analyze round 1 fixes |
| `ccd8ab2` | `53cc381` | Merge branch '007-per-symbol-settings' into develop |
| `cda9b00` | `e7b425c` | fix: restore the chart page after a web page reload |
| `cdffaae` | `fc85247` | Merge branch 'develop' into main |
| `d0b4025` | `999307a` | chore(005): Android debugging tools, VS Code launch configurations, do |
| `e119d09` | `a9df9da` | docs: add design-first rule with Mermaid UML diagrams |
| `e291c1d` | `a329859` | feat: add MACD sub-chart indicator |
| `e388859` | `59ea6bc` | feat(020): GitHub workflows (one ci/<item> job per item, session-log), |
| `e4ec6f1` | `7b9b176` | feat(017): coin icons in the watchlist, search and chart title (US1) |
| `e75dc18` | `f067e5a` | Merge branch 'develop' |
| `e9ca82b` | `0acc170` | feat(i18n): in-app language setting and selector (003 US2) |
| `ea41f23` | `7f49787` | Merge branch 'develop' into main |
| `efeff84` | `e729a80` | feat(018): one source failing never affects the others (US4) |
| `f827a41` | `f0de2a0` | chore: use --no-ff for merges into main |
| `f889718` | `50d15f0` | Merge branch 'feature/rsi-volume' into develop |
| `fad19f9` | `7a1e6b2` | feat(010): Dart edit order guard and forwarded port cleanup |
| `fd78ba1` | `630e0ff` | docs(015): plan, research, contract, quickstart and dual design docume |
| `ff3ad23` | `593518d` | feat(012): MVRV Z-Score sub-pane on daily and intraday charts (Phase 3 |

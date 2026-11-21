# Quickstart: Localized UI Text and Language Setting

**Feature**: `003-i18n-language-setting` | Validation guide; details in [contracts/language-selector.md](contracts/language-selector.md) and [data-model.md](data-model.md).

## Prerequisites

- Branch `003-i18n-language-setting`, dev config installed (`scripts/install_dev_config.sh`).
- Before US1 starts: save the allow list baseline for the wording comparison
  (`cp scripts/language_allowlist.txt .dev/003-allowlist-baseline.txt`; `.dev/` is ignored).

## 1. Full check

```bash
scripts/check.sh
```

Expected: analyzer 0 issues, all tests pass (the 117 existing tests, some rewritten, plus the new ones),
language check passes with the success line from the contract, language check tests pass.
`scripts/language_allowlist.txt` does not exist.

## 2. Key parity is enforced by the analyzer

Temporarily delete one member from `lib/l10n/app_strings_en.dart` with the Edit tool and run
`scripts/analyze.sh`. Expected: an error about a missing concrete implementation in `AppStringsEn`.
Restore the member.

## 3. Language check scope

```bash
scripts/test_check_language.sh
```

Expected: every case passes, including "CJK in a string of the Traditional Chinese resource passes",
"CJK in a comment or in `${ }` of the resource fails with its kind" and "CJK in any other `lib/` or `test/`
file fails". The scanner's unit tests run with `scripts/test.sh test/tool`. Manual probe (no `.dart` file is edited by the shell):
create an untracked `lib/language_probe.txt` containing one CJK character (for example with
`python3 -c 'print(chr(0x6e2c))' > lib/language_probe.txt`), run `scripts/check_language.sh` (fails and
names `lib/language_probe.txt:1:`), then delete the file.

## 4. App walkthrough (Web)

```bash
flutter run -d web-server --web-port 8080
```

Open http://localhost:8080 in a Windows browser whose language is English.

1. First start: the watchlist is in Traditional Chinese (FR-007).
2. Open the app bar menu → Language → English: the watchlist switches at once.
3. Open a chart, the indicator sheet and the symbol search: all English; long texts (legend, CVD reset
   buttons, hints) fit at phone width (resize the browser to about 360 px).
4. Reload the page on the chart page: still English (FR-006).
5. Switch back to Traditional Chinese: wording identical to before the feature.

## 5. Wording comparison (one-time, during US1)

A throwaway script under `.dev/` compares each line of `.dev/003-allowlist-baseline.txt` with the Chinese
texts in `lib/l10n/app_strings_zh_hant.dart`; every Chinese fragment of the baseline must appear there.
Report the result in the session log; the script is not committed.

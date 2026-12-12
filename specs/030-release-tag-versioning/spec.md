# Feature Specification: Release Tags, GitHub Releases and Version Numbers

**Feature Branch**: `030-release-tag-versioning`

**Created**: 2026-12-11

**Status**: Implemented

**Input**: User description: "When develop is merged into main, confirm whether to put a tag on it and create a GitHub release (the files of the release must be discussed with me and confirmed), and set up a version numbering rule at the same time."

## Background

`main` holds stable versions only and receives `develop` through pull requests (Constitution, Development Workflow).
It has been merged ten times (2026-11-25 to 2026-12-09), but no merge carries a tag, there is no GitHub release, and the
app's version (`0.1.0+1`) has never changed. A reader of the repository therefore cannot tell which state of `main` is
which version, nor download a build of it, and the app itself cannot say which version it is.

## Clarifications

### Session 2026-12-11

- Q: Where is the release question asked? → A: By the assistant in the session that merges the `develop` → `main`
  pull request; on a yes it runs the project's release script (FR-001).
- Q: Which version rule? → A: Semantic versions staying below 1.0 until the owner declares the app stable: feature →
  MINOR, fixes only → PATCH, BUILD + 1 per release, tag `v<MAJOR.MINOR.PATCH>` (FR-004).
- Q: Which release files? → A: The notes plus an Android APK signed with the debug key, named and described as such
  (FR-009).

### Session 2026-12-12

- Q: Design confirmation, including the FR-007 change of research D2 (the version lives only in the tag; the APK is
  built with it, other builds show "development build")? → A: Confirmed as designed; implementation may start.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Decide on a release at every merge into main (Priority: P1)

When a pull request from `develop` into `main` has been merged, the owner is asked whether this merge becomes a
release. Answering yes produces a tag on the merge commit and a GitHub release with notes; answering no leaves the
merge untagged, as today. The question is never skipped and nothing is published without the yes.

**Why this priority**: it is the request itself; every other story serves this moment.

**Independent Test**: merge a `develop` → `main` pull request in a throwaway repository with a fake GitHub, answer
no once and yes once, and check that only the second merge has a tag and a release.

**Acceptance Scenarios**:

1. **Given** a merged `develop` → `main` pull request, **When** the merge step finishes, **Then** the owner is asked
   whether to release it, with the proposed version number and the proposed notes shown.
2. **Given** the owner answers no, **When** the step ends, **Then** no tag and no release exist for that merge and
   the answer is recorded with the merge.
3. **Given** the owner answers yes, **When** the step ends, **Then** the tag points at the merge commit on `main`,
   the GitHub release uses that tag, and its notes and files are the ones shown before the answer.
4. **Given** a merge into `main` that is not from `develop`, or a merge into `develop`, **When** it finishes,
   **Then** no release question is asked.

---

### User Story 2 - One version number rule (Priority: P1)

Every release has a version number that follows one written rule: what each part means, which part grows for
which kind of change, and how the tag is spelled. The version proposed at the release question follows the rule
from the changes since the previous release, the owner may change it before answering, and the app shows the
version it was built as.

**Why this priority**: a tag without a rule is just a label; the rule is half of the request.

**Independent Test**: from a list of features and fixes merged since the previous release, the proposed version is
the one the rule gives; a version that breaks the rule (lower than the previous one, badly spelled, already used) is
refused before anything is published.

**Acceptance Scenarios**:

1. **Given** the previous release and the features and fixes merged into `main` since, **When** a release is
   proposed, **Then** the proposed version is the one the rule gives.
2. **Given** a version not greater than the previous release, or already tagged, or not in the rule's form,
   **When** the owner confirms it, **Then** the release is refused with the reason and nothing is published.
3. **Given** a released version, **When** the owner looks at the about page of the app installed from the release's
   APK, or at the release, **Then** both show the same version.
4. **Given** a built APK whose version name, version code or signer differs from the release, **When** the release is
   prepared, **Then** it is refused before publishing; an app not built by the release step says "development build".

---

### User Story 3 - Agreed release contents (Priority: P2)

A release carries notes and files that the owner agreed on beforehand. The notes say which features and fixes are
new since the previous release, from the project's own records, and the files are exactly the agreed set.

**Why this priority**: the owner asked to discuss and confirm the contents; the release is only useful once they
are fixed, but tags and versions (P1) are useful without files.

**Independent Test**: create a release in a throwaway repository with a fake GitHub and compare its notes and files
with the agreed list.

**Acceptance Scenarios**:

1. **Given** features and fixes merged since the previous release, **When** the notes are proposed, **Then** each
   one appears once, by number and title, with a link to its specification.
2. **Given** the agreed set of files, **When** the release is created, **Then** it carries exactly those files,
   each built from the tagged commit.
3. **Given** a file that cannot be built, **When** the release is being prepared, **Then** nothing is published and
   the failure is reported.

### Edge Cases

- The first release: there is no previous release, so the notes cover every feature listed in the specification index
  up to that point, and the version is the rule's starting version.
- Earlier merges into `main` (ten of them) stay untagged; no tags are added afterwards.
- The release question is answered later than the merge (the session ended): the answer can still be given later; the
  latest undecided merge may be released or declined, an older undecided merge may only be declined (its changes are
  part of the newer merge).
- GitHub is unreachable while publishing: nothing is half published; the tag and the release are created together
  or the step reports which part exists so it can be finished.
- A release with the same version already exists: refused (User Story 2).
- A merge into `main` that only carries documents still gets the question; the rule decides the version part.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: After every merged pull request from `develop` into `main`, the owner MUST be asked whether it becomes a
  release, by the assistant in the session that merges the pull request; on a yes the assistant runs the project's
  release script, which creates the tag and the release. The script never asks or decides by itself whether to release.
  A merge without a recorded decision MUST be listed at the start of every assistant session until it is decided, so a
  forgotten question cannot go unnoticed.
- **FR-002**: Nothing MUST be tagged or published without the owner's yes for that merge; a no MUST be recorded.
- **FR-003**: A release MUST consist of a tag on the merge commit of `main` and a GitHub release on that tag.
- **FR-004**: Version numbers MUST follow one written rule, kept in the repository: semantic versions
  `MAJOR.MINOR.PATCH+BUILD`, with MAJOR staying 0 until the owner declares the app stable; a release that brings at least
  one feature raises MINOR (PATCH back to 0), a release of fixes or documents only raises PATCH; BUILD grows by one with
  every release; the tag is `v` followed by `MAJOR.MINOR.PATCH` (e.g. `v0.2.0`). The first release starts from the
  stored `0.1.0+1` and is therefore `0.2.0+2` unless the owner changes it.
- **FR-005**: The proposed version MUST follow the rule from the features and fixes merged since the previous release;
  the owner MAY change it before confirming.
- **FR-006**: A version that is not in the rule's form, not greater than the previous release, or already tagged MUST
  be refused before anything is published.
- **FR-007**: The release's tag MUST be the only place where its version is stored; the release's APK MUST be built
  with that version (Android version name and code), and the app MUST show its version on an about page reachable from
  the app; a build not made by the release step MUST say it is a development build. (Changed during planning,
  research D2: storing the version in the project would need an extra pull request into the protected `develop` before
  every release, written before the owner has decided.)
- **FR-008**: Release notes MUST list every feature and fix merged since the previous release once, by number and
  title, linked to its specification.
- **FR-009**: A release MUST carry exactly the agreed files, built from the tagged commit: the notes (GitHub adds the
  source archives itself) and one Android APK signed with the debug key, whose file name says so and holds the version
  (e.g. `fin_chart-v0.2.0-debug-signed.apk`); the notes MUST say that it is debug-signed, for trying the app only, and
  that a later switch to a release key will require uninstalling it first. No web build and no key is attached.
- **FR-010**: A failure while preparing or publishing MUST leave no half-published release, or report exactly which
  part exists.
- **FR-011**: Merges into `develop` and merges into `main` from other branches MUST NOT raise the release question.
- **FR-012**: The release step MUST NOT weaken or skip any check: it starts only after the pull request is merged,
  which already required every check to be green.

### Key Entities

- **Version**: the number of a release in the rule's form; ordered; one per release; the app shows it.
- **Release decision**: per merge of `develop` into `main`: yes (with the version) or no, and when it was made.
- **Release**: tag + GitHub release: version, merge commit, notes, files.
- **Release notes**: the features and fixes since the previous release, each with number, title and link.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every merge of `develop` into `main` after this feature has a recorded release decision (100 %).
- **SC-002**: Every released version is reachable from its tag, its release page and the app's about page, all
  showing the same number.
- **SC-003**: From the merge to a published release the owner answers exactly one question; everything the question
  shows (version, build, kind, features, asset name) comes from one read-only proposal, and one command publishes it
  without further input.
- **SC-004**: No release is ever published with a version that breaks the rule or with files other than the agreed
  ones (0 cases, verified by tests of the refusal paths).

## Assumptions

- The owner is the only person who decides releases; there are no other maintainers.
- The repository is public, so release pages and their files are visible to everyone; nothing secret may be in them.
- Earlier merges into `main` are not tagged afterwards (decided default; can be revisited).
- Releases are published on GitHub only; no app store publication is in scope.
- The existing check flow stays as it is apart from two added check items (the release script tests and the read-only
  release check); branch protection only gains their required contexts. This feature adds a step after a merge into
  `main`.
- The release notes come from the project's existing records (the specification index and the merged features);
  no new hand-written changelog is required.

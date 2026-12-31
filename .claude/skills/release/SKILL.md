---
name: release
description: Releases a new version of the lsst-sqre/rubin-sphinx-technote-workflows reusable workflow — checks that the commit has run from a technote, collects the changelog on a pull request for the user to review (or merges it itself when asked to auto-run the release), tags vX.Y.Z on main, and waits for the user to approve the release environment, which moves the floating major tag that every technote calls. Use when asked to release, cut or prepare a version, collect the changelog, or tag a release in this repo.
---

# Release

A release is one pull request and one tag. "Releasing" in `README.md`
describes the workflow and the repository settings behind it; this is the
order to work in.

Technotes call `ci.yaml` at the floating `v1` tag, so a release reaches
every technote, several hundred repositories, as soon as `v1` moves. This
repository has no tests of its own: step 1 is the test of a release.

Work from a clone of `lsst-sqre/rubin-sphinx-technote-workflows` with `gh`
signed in as a repository administrator (only an administrator can create a
version tag). Ask the user for the Jira ticket if they have not named one:
branches are `tickets/DM-XXXXX-…`, and pull request titles start with
`DM-XXXXX:`.

The user reviews the release pull request. Open it, then wait: they may
change the wording of the changelog, merge it themselves, or tell you to
merge it. Merge it without waiting only when the user has asked to
**auto-run** the release, which is usual for a release that only updates
actions. Auto-run covers that merge and nothing else: every check still has
to pass.

Being asked to release covers pushing the tag, once the pull request is
merged and the checks of step 4 pass. If a check fails, stop and tell the
user: do not merge or tag around it. Never approve the `release` environment
yourself. That approval is the human check on the release.

## 1. See what is unreleased, and that it has run in a technote

1. Run `.claude/skills/release/scripts/unreleased.sh`. It lists the
   changelog fragments, the reusable workflows that differ from the last
   release, and each action in them whose version changed. With no
   fragments and no workflow changed, there is nothing to release.
2. The commit to release is `origin/main`. Ask the user which technote has
   run it, or which one to use. To run it, change the `uses:` line of that
   technote's workflow, on a branch of the technote, to the commit:

   ```yaml
   uses: lsst-sqre/rubin-sphinx-technote-workflows/.github/workflows/ci.yaml@<SHA of origin/main>
   ```

   Push the branch. The push runs `build` and then `upload`, and both must
   pass. Delete the branch afterwards: the technote keeps calling `@v1`. If
   `upload` fails because the documentation host is unreachable and not
   because of the workflow, ask the user whether to wait. Keep the SHA for
   step 4.

## 2. Collect the changelog on a pull request

1. Branch from `origin/main` as `tickets/DM-XXXXX-release-X.Y.Z`. Dependabot
   pull requests add no fragment, so write one now for the actions that the
   fragments do not cover (`changelog.d/<date>_actions.md`, under
   `### Other changes`): "The workflow runs version 7.0.1 of
   `actions/checkout`, up from version 4." Name each action in backticks
   and give each one its own version, straight after its name or as
   "version X of" before it. `check-release.sh` reads a version as
   belonging to the name it stands next to, so one version for two names
   ("`a` and `b` 7.0.1") fails for one of them. Add the version in the last
   release, and say what a technote will notice, if anything. Do the same
   for a workflow change that has no fragment to explain it.
2. Choose the version from the fragments: a "New features" entry is a minor
   version, anything else a patch. A "Backwards-incompatible changes" entry
   is a new major version, which no technote receives: each stays on the
   old major tag until its own `uses:` line is changed. Check with the user
   before releasing one.
3. Run `uvx scriv collect --version X.Y.Z`, then edit the new section of
   `CHANGELOG.md`. scriv only concatenates the fragments: join the lists it
   leaves under one heading (it separates them with a blank line), and
   rewrite entries that describe the same thing twice, such as two updates
   of one action. The section becomes the release notes, word for word.
4. Commit as `Collect changelog for X.Y.Z`.
5. Run `.claude/skills/release/scripts/check-release.sh X.Y.Z HEAD` and fix
   what it reports. It reads the commit, not the working tree, so commit
   each fix before running it again.
6. Open a pull request titled `DM-XXXXX: Prepare the X.Y.Z release`.

## 3. Wait for the user's review, then merge

Unless the user asked to auto-run the release, stop here. Give the user the
pull request's link and the release notes that `check-release.sh` printed,
and say that the heading carries today's date, which has to be the day the
tag is pushed. Then wait for one of:

- The user merges it. Go on to step 4.
- The user tells you to merge it. Merge it as below.
- The user changes the wording on the branch, or asks you to. After every
  change, once it is committed and in your clone, run
  `check-release.sh X.Y.Z HEAD` again and tell them the result.

If the user asked to auto-run the release, merge it as below without
waiting.

To merge, first bring the branch up to date:

- If the day has changed since the changelog was collected, change the date
  in the heading to today's.
- If `main` has moved since the branch was cut, rebase the branch (do not
  use "Update branch") and run `unreleased.sh` again: whatever landed is now
  part of the release and belongs in its notes. A change to the notes goes
  back to the user unless the release is auto-run. If a reusable workflow
  changed, go back to step 1 for the new commit.

Commit and push what you changed, then run `check-release.sh X.Y.Z HEAD`
once more and merge with `gh pr merge <n> --merge --delete-branch` (merge
commits only). The repository runs no checks on pull requests.

## 4. Tag, and ask for the approval

1. Run `.claude/skills/release/scripts/check-release.sh X.Y.Z`. It checks
   `origin/main`: the changelog, the date and that the tag is new. The date
   in the heading is the day the tag is pushed. If the merge happened on an
   earlier day, fix the date with another pull request first, under the
   same rule as step 3. Then confirm that the workflows are the ones that
   ran in the technote:

   ```sh
   git diff --stat <SHA from step 1> origin/main -- .github/workflows/
   ```

   The output must be empty.
2. Tag the commit by name, never whatever is checked out:

   ```sh
   git fetch origin && git tag vX.Y.Z origin/main && git push origin vX.Y.Z
   ```

   A version tag cannot be moved or deleted. A tag on the wrong commit uses
   up that version.
3. Find the `Release` run
   (`gh run list --workflow this-release.yaml --limit 1`), wait for its
   `verify` job to pass, and give the user the run's URL with the request to
   approve the `release` environment (**Review deployments**). The summary
   of `verify` shows the release notes. If `verify` fails, nothing has been
   published and the major tag has not moved: fix the cause on `main` and
   release the next patch version.
4. After the approval, wait for the run to finish, then confirm the result:

   ```sh
   git ls-remote --tags origin 'v*'    # vX and vX.Y.Z are the same commit
   gh release view vX.Y.Z --json url,isDraft
   ```

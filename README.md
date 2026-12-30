# rubin-sphinx-technote-workflows

**Reusable GitHub Actions workflows for building Sphinx-based Rubin technotes.**

## ci.yaml

The [ci.yaml](.github/workflows/ci.yaml) workflow runs a Sphinx/reStructuredText technote build and uploads the HTML product to _LSST the Docs._ [This workflow is used by the reStructuredText Technote template.](https://github.com/lsst/templates/tree/main/project_templates/technote_rst)

Usage example:

```yaml
name: CI

'on': [push, pull_request, workflow_dispatch]

jobs:
  call-workflow:
    uses: lsst-sqre/rubin-sphinx-technote-workflows/.github/workflows/ci.yaml@v1
    with:
      handle: sqr-065
      apt_packages: 'graphviz'
    secrets:
      ltd_username: ${{ secrets.LTD_USERNAME }}
      ltd_password: ${{ secrets.LTD_PASSWORD }}
```

### Inputs

- `handle` (string, required). The lower-cased document handle, used as the subdomain for publishing to the `lsst.io` site.
- `apt_packages` (string, optional). The packages to install via `apt-get install` into the Ubuntu CI environment. For example, to install both `graphviz` and `imagemagick` use `apt_packages: 'graphviz imagemagick'`.
- `build_command` (string, optional). The shell command run to build the document. By default, the command is `make html` so that you can add pre- and post-build steps through the `Makefile`. However, you can explicitly change the build script through this input if required.
- `upload` (boolean, optional). A boolean flag to enable uploading the build to `lsst.io`. The default is to upload. Disable uploads by setting upload: false`.

### Secrets

- `ltd_username` (required). The account username for the LTD service. Generally this is the org-wide GitHub Actions Secret, `ltd_username: ${{ secrets.LTD_USERNAME }}`. If `inputs.upload` is `false`, this can be left as an empty string.
- `ltd_password` (required). The account password for the LTD service. Generally this is the org-wide GitHub Actions Secret, `ltd_username: ${{ secrets.LTD_PASSWORD }}`. If `inputs.upload` is `false`, this can be left as an empty string.

### Jobs and permissions

The workflow runs two jobs, which appear in the calling repository as `<calling job> / build` and `<calling job> / upload`:

- `build` checks out the technote, installs its `requirements.txt`, runs pre-commit (if the repository has a `.pre-commit-config.yaml`) and runs the build command. It has a read-only token (`contents: read`) and no secrets.
- `upload` uploads the HTML from `build` to _LSST the Docs_ with the `ltd_username` and `ltd_password` secrets. It runs for `push` and `workflow_dispatch` events when `upload` is enabled, and is skipped otherwise. It does not check out the repository. If only the upload fails, re-run that job on its own.

The calling job needs no `permissions` key. If it sets one, it must include `contents: read`.

## Developer guide

This repository enables us to centrally maintain the GitHub Actions workflows for Sphinx/reStructuredText technotes through [reusable workflows](https://docs.github.com/en/actions/using-workflows/reusing-workflows).

Technotes call `ci.yaml` at the floating `v1` tag, so a release reaches every technote as soon as `v1` moves. Keep the inputs, secrets and job names of the workflow compatible within a major version. If existing technotes will no longer operate under a new version of this workflow, bump the major version to `v2`.

To try a change before releasing it, point the workflow of a technote at the branch or commit, on a branch of that technote:

```yaml
uses: lsst-sqre/rubin-sphinx-technote-workflows/.github/workflows/ci.yaml@tickets/DM-00000
```

### Changelog

A pull request that changes what a technote gets from the workflow adds a changelog fragment, `changelog.d/<date>_<topic>.md`, that says what a technote calling the workflow will notice (`uvx scriv create` scaffolds one from the template). The fragments are collected into [CHANGELOG.md](CHANGELOG.md) with [scriv](https://scriv.readthedocs.io) when a release is prepared, and the version's section becomes the notes of the GitHub release. The scriv configuration is `changelog.d/scriv.ini`.

Dependabot pull requests add no fragment. An action that the workflow runs is code that runs in every technote, so its updates are written into the changelog when the release is prepared. `.claude/skills/release/scripts/unreleased.sh` lists each action whose version changed since the last release.

### Releasing

A release reaches every technote as soon as `v1` moves, and this repository has no tests of its own. Before releasing, run the commit to be released from a technote as described above, referenced by its commit SHA, and check that the `build` and `upload` jobs pass.

1. On a branch, write a fragment for each action update that has none, then run:

   ```sh
   uvx scriv collect --version X.Y.Z
   ```

   This moves the fragments into a new `## X.Y.Z (date)` section at the top of `CHANGELOG.md` and deletes them. Choose the semantic version based on compatibility for users of this workflow. Review and edit the section, which becomes the release notes word for word, then open a pull request and merge it. The date in the heading is the day the tag is pushed.
2. Tag `vX.Y.Z` on `main` and push the tag with `git`, naming the commit so that it does not depend on what is checked out:

   ```sh
   git fetch origin && git tag vX.Y.Z origin/main && git push origin vX.Y.Z
   ```

   The tag must have exactly that form and point to a commit on `main`, and only a repository administrator can create it. A version tag cannot be moved or deleted afterwards, so a tag on the wrong commit uses up that version. Do not create the tag by publishing a release from the Releases page: that release is public before the checks and the approval have happened.
3. The tag starts the [Release](.github/workflows/this-release.yaml) workflow, which runs two jobs:
   - `verify` checks that the tag has the form `vX.Y.Z`, points to a commit on `main` and would move the major version tag forward, that no fragments remain in `changelog.d/`, and that `CHANGELOG.md` has a non-empty `## X.Y.Z` section. Its summary shows the release notes.
   - `release` waits for approval in the `release` environment and repeats the checks. It then moves the major version tag (i.e. `v1`) to the release, or creates it for a new major version, and creates the GitHub release with the changelog section as its notes. It moves the major version tag forward only: it stops if the tag points to a commit that is not an ancestor of the release, so approving an older release late, or re-running an old run, cannot take `v1` back. If a GitHub release already exists for the tag, the job leaves it as it is and still moves the major version tag.
4. Approve the `release` job from the workflow run page (**Review deployments**).

The `release` skill in `.claude/skills/release/` takes Claude Code through these steps, and its `check-release.sh X.Y.Z` script runs the changelog checks of the `verify` job before the tag is pushed.

Release tags are permanent: a tag ruleset blocks moving or deleting `vX.Y.Z` tags, and releases are immutable. If a release is wrong, fix it in a new version.

### Release configuration

Neither job of the release workflow checks the repository out or runs code from it: they read the tags, `main` and `CHANGELOG.md` from git as data. The `release` job creates the GitHub release with its own `GITHUB_TOKEN` (`contents: write`). The other pieces it depends on are repository settings:

| Setting | Purpose |
| ------- | ------- |
| `release` environment | Required reviewer, no administrator bypass, deployments limited to `v*.*.*` tags. |
| Release GitHub App (`rubin-sphinx-technote-wf-release`) | Owned by the organization and installed on this repository only, with the single permission "Contents: Read and write". It is used only to push the floating `vX` tag. |
| `RELEASE_APP_CLIENT_ID` variable and `RELEASE_APP_PRIVATE_KEY` secret of the `release` environment | The App's client ID and private key. The key is readable only by a job running in the environment, so only after approval. The job exchanges it for a one-hour token limited to this repository. |
| Tag ruleset for `vX.Y.Z` | Blocks updating and deleting version tags. |
| Tag ruleset for creating `vX.Y.Z` | Restricts creating version tags to repository administrators. A tag starts the release workflow and is what Dependabot offers to users of the workflow, so no other credential with write access (the release App, a workflow's `GITHUB_TOKEN`) may add one. It is a separate ruleset so that its bypass does not extend to updating or deleting. |
| Tag ruleset for all other tags | Restricts creating any tag outside `v*` to repository administrators. Dependabot reads a bare version tag such as `1.9.9` as a release in the same series as `v1.0.0` and offers its commit to users that pin the workflow by SHA, so the credentials that cannot create a `v` tag must not be able to create one of these either. |
| Tag ruleset for the floating major tags | Restricts creating, updating and deleting `vX` tags to its bypass list, which should hold the release App only so that the `release` job is the one way to move them. The `GITHUB_TOKEN` is not on it. |
| Branch ruleset for `main` | Requires a pull request and blocks force pushes and deletion. |

To set up the release App (an organization owner does this once):

1. Register a GitHub App owned by `lsst-sqre` named `rubin-sphinx-technote-wf-release` (GitHub limits an App's name to 34 characters, which the repository's full name would exceed). Set the homepage URL to this repository, turn the webhook off, grant the repository permission "Contents: Read and write" and nothing else, and choose "Only on this account".
2. Install the App on `lsst-sqre` with only this repository selected.
3. Generate a private key for the App, then store the App's client ID and the key in the `release` environment:

   ```sh
   gh variable set RELEASE_APP_CLIENT_ID --repo lsst-sqre/rubin-sphinx-technote-workflows --env release --body '<client ID>'
   gh secret set RELEASE_APP_PRIVATE_KEY --repo lsst-sqre/rubin-sphinx-technote-workflows --env release < private-key.pem
   rm private-key.pem
   ```

4. Add the App to the bypass list of the "Major version tags" ruleset, and to no other ruleset.

To rotate the key, generate a new one in the App's settings, set the secret again and delete the old key there.
Do not use this App in another workflow or store its key anywhere else: whatever holds the key can move the major tag.

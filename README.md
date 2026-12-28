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

### Releasing

1. Merge the change to `main` through a pull request.
2. Create a release on `main` using the GitHub Releases UI and assign a new tag with a semantic version of the form `vX.Y.Z`. Choose the semantic version based on compatibility for users of this workflow.
3. The tag starts the [Update Major Version Tag](.github/workflows/this-release.yaml) workflow, whose `release` job waits for approval in the `release` environment. Approve it from the workflow run page (**Review deployments**). The job then moves the major version tag (i.e. `v1`) to the release, or creates it for a new major version.

The tag must have exactly the form `vX.Y.Z` and point to a commit on `main`, or the job stops without moving the major version tag.

Only a repository administrator can create a `vX.Y.Z` tag, so an administrator publishes the release. Release tags are permanent: a tag ruleset blocks moving or deleting `vX.Y.Z` tags, and releases are immutable. If a release is wrong, fix it in a new version.

### Release configuration

The `release` job runs no code from the repository. The pieces it depends on are repository settings:

| Setting | Purpose |
| ------- | ------- |
| `release` environment | Required reviewer, no administrator bypass, deployments limited to `v*.*.*` tags. |
| Release GitHub App (`rubin-sphinx-technote-workflows-release`) | Owned by the organization and installed on this repository only, with the single permission "Contents: Read and write". It is used only to push the floating `vX` tag. |
| `RELEASE_APP_CLIENT_ID` variable and `RELEASE_APP_PRIVATE_KEY` secret of the `release` environment | The App's client ID and private key. The key is readable only by a job running in the environment, so only after approval. The job exchanges it for a one-hour token limited to this repository. |
| Tag ruleset for `vX.Y.Z` | Blocks updating and deleting version tags. |
| Tag ruleset for creating `vX.Y.Z` | Restricts creating version tags to repository administrators. A tag starts the release workflow and is what Dependabot offers to users of the workflow, so no other credential with write access (the release App, a workflow's `GITHUB_TOKEN`) may add one. It is a separate ruleset so that its bypass does not extend to updating or deleting. |
| Tag ruleset for all other tags | Restricts creating any tag outside `v*` to repository administrators. Dependabot reads a bare version tag such as `1.9.9` as a release in the same series as `v1.0.0` and offers its commit to users that pin the workflow by SHA, so the credentials that cannot create a `v` tag must not be able to create one of these either. |
| Tag ruleset for the floating major tags | Restricts creating, updating and deleting `vX` tags to its bypass list, which should hold the release App only so that the `release` job is the one way to move them. The `GITHUB_TOKEN` is not on it. |
| Branch ruleset for `main` | Requires a pull request and blocks force pushes and deletion. |

To set up the release App (an organization owner does this once):

1. Register a GitHub App owned by `lsst-sqre` named `rubin-sphinx-technote-workflows-release`. Set the homepage URL to this repository, turn the webhook off, grant the repository permission "Contents: Read and write" and nothing else, and choose "Only on this account".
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

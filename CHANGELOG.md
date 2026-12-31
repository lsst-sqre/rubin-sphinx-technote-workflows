# Change log

Versions 1.0.0 through 1.6.0 are described on the [releases page](https://github.com/lsst-sqre/rubin-sphinx-technote-workflows/releases).

<!-- scriv-insert-here -->

<a id='changelog-1.7.0'></a>
## 1.7.0 (2026-12-31)

### New features

- The workflow now runs as two jobs, which appear in the calling repository as `<calling job> / build` and `<calling job> / upload`. `build` builds the technote with a read-only token and no secrets. `upload` holds the _LSST the Docs_ credentials and publishes the site that `build` hands it, without checking out the repository. `upload` is skipped where the upload step was skipped before: on pull requests and when the `upload` input is `false`. If only the upload fails, re-run that job on its own.

### Other changes

- A calling job that sets its own `permissions` must include `contents: read`. Calling jobs without a `permissions` key need no change.
- The checkout no longer leaves the `GITHUB_TOKEN` in the repository's git configuration, so a build command cannot make authenticated git requests with it.
- Runs that upload store the built site in the calling repository for seven days, as the `technote-html-<handle>` artifact. A symbolic link in the site is stored as the file it points to, and a link that points to nothing fails the `build` job on those runs.
- The `upload` job fails if the `handle` input contains anything other than letters, digits and hyphens.
- The workflow references the actions it runs by commit SHA.
- The workflow runs version 7.0.1 of `actions/checkout`, up from version 4, and version 7.1.0 of `actions/setup-python`, up from version 5.
- The `build` job installs and runs pre-commit itself, in place of `pre-commit/action`, and caches the hook environments with version 6.1.0 of `actions/cache`. `pre-commit/action` called `actions/cache` by a floating tag. The hooks run as before, on all files.
- With these three updates, technote builds no longer show the "Node.js 20 is deprecated" warning.
- The site passes from `build` to `upload` with version 7.0.2 of `actions/upload-artifact` and version 8.0.2 of `actions/download-artifact`.
- The `upload` job runs version 1.2.4 of `lsst-sqre/ltd-upload`, referenced by commit SHA. That version installs LTD Conveyor and its dependencies at locked versions and hashes, in a virtual environment of its own, and passes the project name and the site directory to `ltd upload` as literal arguments. Technotes already run it: until now this workflow called the action by its `v1` tag, which moved to 1.2.4 on 2026-12-31.
- Releases of this repository are published by the `Release` workflow when a `vX.Y.Z` tag is pushed. A job that runs in the `release` environment, after a reviewer's approval, moves the floating major tag as a GitHub App dedicated to releases of this repository, replacing `nowactions/update-majorver`, and creates the GitHub release from `CHANGELOG.md`.

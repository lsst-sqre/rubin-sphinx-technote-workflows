### New features

- The workflow now runs as two jobs, which appear in the calling repository as `<calling job> / build` and `<calling job> / upload`. `build` builds the technote with a read-only token and no secrets. `upload` holds the _LSST the Docs_ credentials and publishes the site that `build` hands it, without checking out the repository. `upload` is skipped where the upload step was skipped before: on pull requests and when the `upload` input is `false`. If only the upload fails, re-run that job on its own.

### Other changes

- A calling job that sets its own `permissions` must include `contents: read`. Calling jobs without a `permissions` key need no change.
- The checkout no longer leaves the `GITHUB_TOKEN` in the repository's git configuration, so a build command cannot make authenticated git requests with it.
- Runs that upload store the built site in the calling repository for seven days, as the `technote-html-<handle>` artifact. A symbolic link in the site is stored as the file it points to, and a link that points to nothing fails the `build` job on those runs.
- The `upload` job fails if the `handle` input contains anything other than letters, digits and hyphens.
- The workflow references the actions it runs by commit SHA.
- Releases of this repository are published by the `Release` workflow when a `vX.Y.Z` tag is pushed. A job that runs in the `release` environment, after a reviewer's approval, moves the floating major tag as a GitHub App dedicated to releases of this repository, replacing `nowactions/update-majorver`, and creates the GitHub release from `CHANGELOG.md`.

### Other changes

- The `build` job installs and runs pre-commit itself, in place of `pre-commit/action`, and caches the hook environments with `actions/cache`, referenced by commit SHA. `pre-commit/action` called `actions/cache` by a floating tag, which put a "Node.js 20 is deprecated" warning on every technote build. The hooks run as before, on all files.

### Other changes

- The `upload` job runs version 1.2.4 of `lsst-sqre/ltd-upload`, referenced by commit SHA. That version installs LTD Conveyor and its dependencies at locked versions and hashes, in a virtual environment of its own, and passes the project name and the site directory to `ltd upload` as literal arguments. Technotes already run it: until now this workflow called the action by its `v1` tag, which moved to 1.2.4 on 2026-12-31.

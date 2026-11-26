# AL-Go workflows (inactive)

These are the AL-Go for GitHub workflows of the ORANGE repositories, parked here so that GitHub does **not** run them.
GitHub only runs workflows from `.github/workflows`.

To activate AL-Go: rename this folder to `.github/workflows` (without this README), push, and check the self-hosted runner and the `ORANGE_DEV` environment secrets first. Continuous deployment to ORANGE_DEV stays off (`.AL-Go/settings.json`, `ContinuousDeployment: false`).

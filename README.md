# CI

GitHub Actions runs for a private project: checks and simulations.

This repository is public, so it holds only the files that start a run. Code is fetched with a key while a run works, all output goes to private storage, and the logs here only say passed or failed.

| File | Use |
|---|---|
| `.github/workflows/checks.yml` | Every 10 minutes, tests new commits of open pull requests and `main` |
| `.github/workflows/simulations.yml` | Plays one requested simulation, split over many machines |
| `scripts/` | The steps both use |

**Never** print project output here, upload artifacts or use the Actions cache. All three are public.

| Secret | What it is |
|---|---|
| `PROJECT_REPO`, `RESULTS_REPO` | Names of the private repositories |
| `PROJKEY` (environment `Proj`) | Token that reads the project and marks commits as passed or failed. It can't change code |
| `RESULTS_KEY` | Token that only writes to the results repository |

# CI

GitHub Actions runs for a private project: checks and simulations.

This repository is public, so it holds only the files that start a run. Code is fetched with a key while a run works, all output is locked with a key that only the team has, and the logs here only say passed or failed.

| File | Use |
|---|---|
| `.github/workflows/checks.yml` | Every 10 minutes, tests new commits of open pull requests and `main` |
| `.github/workflows/simulations.yml` | Plays one requested simulation, split over many machines |
| `.github/workflows/second-project.yml` | Tests new commits of a second private project and reports passed or failed to it |
| `scripts/` | The steps they use |

**Never** print project output here, upload anything that isn't locked (`seal` in `scripts/lib.sh`) or use the Actions cache. All of it is public. Locked files are deleted after one day.

`results.pem` and `results-2.pem` are the public certificates of two team members. They can only lock files, not open them. Every result is locked for both, and either private key opens it. `results-second.pem` does the same for the second project's output, which only that project's owner can open.

| Secret | What it is |
|---|---|
| `PROJECT_REPO`, `RESULTS_REPO` | Names of the private repositories |
| `PROJKEY` (environment `Proj`) | Token that only reads the two private repositories |
| `PROJECT2_REPO`, `PROJECT2_KEY` (environment `Proj`) | Name of the second private repository, and a token that reads it and sets commit statuses there |

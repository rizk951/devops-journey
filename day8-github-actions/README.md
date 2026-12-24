# Day 8: CI with GitHub Actions

The workflow files live in `.github/workflows/`, where GitHub requires them.

- [ci.yml](../.github/workflows/ci.yml): lint the Dockerfile, build the image tagged with the commit sha, test it, push it to GHCR from main
- [day7-compose.yml](../.github/workflows/day7-compose.yml): start the Compose stack on a clean runner and check the app through nginx

# Repository guidelines

- Pin the GitFS version, upstream repository, exact commit and Rust toolchain series in `VERSIONS`. Keep versions out of Debian rules.
- Keep Makefile targets small, with tab-indented recipes and uppercase variable names. Use two spaces for GitHub Actions YAML.
- Use debhelper conventions under `debian-gitfs/`. The upstream archive contains vendored crates. Keep package compilation and tests offline.
- Run `make build SERIES=noble` on a matching Ubuntu system. Inspect source and binary metadata, logs, tests and extracted executable. Review all matrix results before release.
- Keep commits short, imperative and scoped. Explain any series, dependency or version changes in the pull request.
- Never commit secrets. The ppa job can import the PGP key only after a successful release on master from GitHub Secrets. Check the per-series changelogs and verify signatures before uploading to Launchpad.
- See [README.md](README.md) for dependencies, output paths and release triggers.

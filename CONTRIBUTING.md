# Contributing

Thank you for helping. Small fixes can go straight into a pull request. For anything larger, please open an issue first, so that we can agree on the approach before you invest time.

Found a security problem? Please do not open an issue, see [SECURITY.md](SECURITY.md).

## Build and test

You need Linux with Docker and Git.

```bash
git clone https://github.com/OZON08/openvpn-server
cd openvpn-server
docker build -t openvpn-server:test .
tests/run.sh openvpn-server:test
```

To try your image together with the web interface, use the development environment of [openvpn-ui](https://github.com/OZON08/openvpn-ui). It takes the default files from the `openvpn-server` directory next to it:

```bash
git clone https://github.com/OZON08/openvpn-ui ../openvpn-ui
SERVER_IMAGE=openvpn-server:test ../openvpn-ui/dev/dev.sh up
```

## Where things are

| Path | Content |
|---|---|
| `Dockerfile`, `docker-entrypoint.sh` | image and start |
| `bin/` | scripts inside the container, such as the check of `server.conf` |
| `server.conf`, `config/` | default configuration |
| `tests/` | tests that run inside the container |

## Rules

- **Tests:** a bug fix comes with a check in `tests/container.sh` that fails without it.
- **Security:** the container starts as root, and `openvpn-ui` can write `server.conf` and `config/`. Treat these files as untrusted input. No passwords or keys in the repository.
- **Code:** source and comments in English, short, and in the style of the file.
- **Changelog:** describe what users notice in `CHANGELOG.md`. The file is written in German; English entries are welcome.

## Pull requests

1. Fork the repository and create a branch.
2. Make one change per pull request.
3. Choose `OZON08/openvpn-server` as the base repository. GitHub may suggest `d3vilh/openvpn-server`, the project this one is based on. With the GitHub CLI, run `gh repo set-default OZON08/openvpn-server` once.
4. `main` is protected and the tests must pass. OZON08 reviews and merges.

By contributing you agree that your work is published under the [MIT License](LICENSE).

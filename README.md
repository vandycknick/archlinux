# Arch Linux Container Image

This repository builds an Arch Linux container image for `linux/amd64` and
`linux/arm64`.

## Development Shell

Enter the Nix development shell to get the Docker CLI and Docker credential
helpers on your `PATH`:

```sh
nix develop
```

If Nix refuses to evaluate untracked files in a repository with no initial
commit, use:

```sh
nix develop path:$PWD
```

## Local Builds

Build for the current Docker/Buildx builder platform:

```sh
make build
```

Build for a specific platform:

```sh
make build PLATFORM=linux/amd64
make build PLATFORM=linux/arm64
```

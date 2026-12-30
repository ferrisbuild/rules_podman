# rules_podman

<p>
  <a href="https://github.com/ferrisbuild"><img src="https://img.shields.io/badge/FerrisBuild-OSS-F54900?style=flat-square" alt="FerrisBuild OSS" /></a>
  <a href="https://registry.bazel.build/modules/ferris_rules_podman"><img src="https://img.shields.io/badge/BCR-ferris__rules__podman-F54900?style=flat-square" alt="Bazel Central Registry" /></a>
  <a href="https://bazel.build"><img src="https://img.shields.io/badge/Bazel-8.x%20%7C%209.x-F54900?style=flat-square" alt="Bazel 8.x and 9.x" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-F54900?style=flat-square" alt="Apache-2.0 License" /></a>
</p>

Bazel rules and bzlmod toolchain for [Podman](https://podman.io). Download SHA-256-verified Podman binaries through Bazel and run containers or Kubernetes manifests from your workspace without installing Podman globally.

## Quickstart (bzlmod)

`rules_podman` is published to the Bazel Central Registry as `ferris_rules_podman`. Add it to your `MODULE.bazel`:

```starlark
bazel_dep(name = "ferris_rules_podman", version = "0.1.1")

podman = use_extension("@ferris_rules_podman//:extensions.bzl", "podman")
use_repo(podman, "podman")
```

`rules_podman` registers its default host toolchain automatically (`@ferris_rules_podman//:podman_toolchain`).

Define a container in `BUILD.bazel`:

```starlark
load("@ferris_rules_podman//:defs.bzl", "podman_container")

podman_container(
    name = "postgres",
    image = "docker.io/library/postgres:16",
    ports = {"5432": "5432"},
    env = {
        "POSTGRES_PASSWORD": "mysecretpassword",
        "POSTGRES_DB": "mydb",
    },
    volumes = {
        ":init.sql": "/docker-entrypoint-initdb.d/init.sql",
    },
)
```

Run it:

```bash
bazel run //:postgres
bazel run //:postgres.logs
bazel run //:postgres.bash
bazel run //:postgres.stop
```

## Features

- **Bazel-managed binaries**: Downloads SHA-256-verified Podman (`v5.5.2`) and helper binaries (`gvproxy`, `vfkit` on macOS) for the host platform through bzlmod. macOS and Windows use official `containers/podman` remote releases (`version`, default `v5.5.2`); Linux uses the third-party `mgoltzsche/podman-static` static build (`linux_static_version`, default `v5.5.2`).
- **Container lifecycle rules**: Idempotent `podman_container` and `container_run` rules with `.stop`, `.logs`, and `.bash` helper targets, plus optional `oci_load` integration.
- **Kubernetes pods**: `podman_play_kube` macro generating deploy (`:target`) and teardown (`:target.down`) executables.
- **Developer shell integration**: Works with [`bazel_env.bzl`](https://github.com/buildbuddy-io/bazel_env.bzl) to put `podman` on your `PATH`.

## Customizing the toolchain

To override versions, URLs, or SHA-256 checksums, declare a `podman.toolchain` tag in your root `MODULE.bazel`. Provide matching `*_sha256_override` entries whenever you override versions or URLs so downloads stay verified and `MODULE.bazel.lock` remains reproducible:

```starlark
podman = use_extension("@ferris_rules_podman//:extensions.bzl", "podman")
podman.toolchain(
    name = "podman",
    version = "v5.5.2",
    linux_static_version = "v5.5.2",
    gvproxy_version = "v0.7.3",
    vfkit_version = "v0.6.1",
)
use_repo(podman, "podman")
```

### First-Time Setup

**Linux:** No VM setup is required. Podman runs natively.

**macOS & Windows:** Podman requires a Linux VM (`podman machine`). Run once:

```bash
bazel run @podman//:setup
bazel run @podman//:podman -- machine init
bazel run @podman//:podman -- machine start
```

Verify the toolchain:

```bash
bazel run @podman//:podman -- info
```

## Usage

### Run Podman directly

```bash
bazel run @podman//:podman -- run --rm docker.io/library/alpine echo "Hello from Podman"
bazel run @podman//:podman -- ps -a
```

### Local OCI images (`oci_load`)

Pass an executable `oci_load` target label to `image` (with optional `tag = "my-app:latest"`) to load a Bazel-built OCI image before starting the container, or load `container_run`, `container_stop`, `container_logs`, and `container_bash` individually from `@ferris_rules_podman//:defs.bzl` or `@ferris_rules_podman//:container.bzl`.

### Kubernetes manifests (`podman_play_kube`)

Deploy a Kubernetes YAML or JSON manifest with `podman play kube`:

```starlark
load("@ferris_rules_podman//:defs.bzl", "podman_play_kube")

podman_play_kube(
    name = "app",
    manifest = "deployment.yaml",
)
```

Commands:

- Deploy: `bazel run //:app`
- Teardown: `bazel run //:app.down`

## Shell Integration with `bazel_env`

Expose the Bazel-managed `podman` binary on your `PATH` via [`bazel_env.bzl`](https://github.com/buildbuddy-io/bazel_env.bzl):

```starlark
# MODULE.bazel
bazel_dep(name = "bazel_env.bzl", version = "0.3.0")
```

```starlark
# BUILD.bazel
load("@bazel_env.bzl", "bazel_env")

bazel_env(
    name = "bazel_env",
    tools = {
        "podman": "@podman//:podman",
    },
)
```

Then run `bazel run //:bazel_env` and follow its `direnv` instructions.

## Common errors and fixes

- **Unverified download or non-reproducible lockfile after changing `version` / `*_urls_override`:** Default SHA-256 digests only match the pinned default versions (`v5.5.2`, `v0.7.3`, `v0.6.1`). When overriding `version`, `linux_static_version`, `gvproxy_version`, `vfkit_version`, or any `*_urls_override`, also set matching `sha256_override`, `gvproxy_sha256_override`, or `vfkit_sha256_override` entries keyed by `<os>_<arch>` (for example `"linux_amd64"`, `"darwin_arm64"`).
- **macOS `podman machine start` fails to find `gvproxy` or `vfkit`:** Run `bazel run @podman//:setup` once so `~/.config/containers/containers.conf` points `helper_binaries_dir` to Bazel's downloaded `gvproxy` and `vfkit` binaries, then run `bazel run @podman//:podman -- machine init` and `machine start`.
- **`podman: command not found` in shell scripts outside `bazel run`:** Wire `@podman//:podman` into `bazel_env` (see above) and activate `direnv`, or invoke Podman directly via `bazel run @podman//:podman -- <args>`.
- **`container_run ... loader target ... must be executable`:** Labels starting with `//`, `:`, or `@` are treated as executable `oci_load` loader targets. For a remote registry image, pass an image reference string such as `"docker.io/library/postgres:16"` instead of a Bazel label.
- **`Invalid container name`:** Container target names must match `[a-zA-Z0-9][a-zA-Z0-9_.-]*` with no spaces or shell metacharacters.

## Bazel Compatibility

- **Bazel 8** (pinned in `.bazelversion`): CI runs `bazel test --lockfile_mode=error -- //...` (rules, mock execution, and stardoc drift checks) on Linux and macOS.
- **Bazel 9**: CI runs `bazel test --lockfile_mode=off -- //tests/...` on Linux (the committed `MODULE.bazel.lock` targets Bazel 8), and BCR presubmit validates `e2e/smoke` on both Bazel `8.x` and `9.x`.

## Reference Documentation

- [Container Rules](docs/container.md)
- [Kubernetes Rules](docs/kube.md)
- [LLM Summary](llms.txt)

Regenerate generated docs with `bazel run //docs:update_docs`.

## License

Apache License 2.0. See [LICENSE](LICENSE).

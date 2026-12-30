---
name: rules-podman
description: >
  Install and configure ferrisbuild/rules_podman in a Bazel Bzlmod workspace
  to run local containers (podman_container, container_run), Kubernetes pods
  (podman_play_kube), or expose a Bazel-managed Podman binary via bazel_env.
---

# rules_podman

Use this skill when adding or configuring `rules_podman` in a Bazel (Bzlmod) repository (Bazel 8.x or 9.x). Its module name in the Bazel Central Registry is `ferris_rules_podman`.

## 1. Add the Bzlmod dependency (`MODULE.bazel`)

```starlark
bazel_dep(name = "ferris_rules_podman", version = "0.1.1")

podman = use_extension("@ferris_rules_podman//:extensions.bzl", "podman")
use_repo(podman, "podman")
```

Do not register `@ferris_rules_podman//:podman_toolchain` manually; `rules_podman` already registers its default host toolchain.

Only add a `podman.toolchain(...)` tag in the root `MODULE.bazel` when overriding versions or URLs. Whenever you override `version`, `linux_static_version`, `gvproxy_version`, `vfkit_version`, or any `*_urls_override`, also provide matching `sha256_override`, `gvproxy_sha256_override`, or `vfkit_sha256_override` entries keyed by `<os>_<arch>` (`linux_amd64`, `linux_arm64`, `darwin_amd64`, `darwin_arm64`, `windows_amd64`, `windows_arm64`).

## 2. Wire targets (`BUILD.bazel`)

Load public symbols from `@ferris_rules_podman//:defs.bzl`:

- **Local service container** (creates `:postgres`, `:postgres.stop`, `:postgres.logs`, `:postgres.bash`; if `name` ends with `.run`, companion targets strip `.run`):

```starlark
load("@ferris_rules_podman//:defs.bzl", "podman_container")

podman_container(
    name = "postgres",
    image = "docker.io/library/postgres:16",
    ports = {"5432": "5432"},
    env = {"POSTGRES_PASSWORD": "postgres"},
    volumes = {":init.sql": "/docker-entrypoint-initdb.d/init.sql"},
)
```

- **Bazel-built `oci_load` image**: pass the executable `oci_load` label to `image` and specify `tag`:

```starlark
podman_container(
    name = "api",
    image = "//cmd/api:image_load",
    tag = "localhost/api:latest",
    ports = {"8080": "8080"},
)
```

- **Kubernetes manifest** (creates `:stack` and `:stack.down`):

```starlark
load("@ferris_rules_podman//:defs.bzl", "podman_play_kube")

podman_play_kube(
    name = "stack",
    manifest = "pod.yaml",
)
```

- **Developer PATH integration (`bazel_env.bzl`)**:

```starlark
load("@bazel_env.bzl", "bazel_env")

bazel_env(
    name = "bazel_env",
    tools = {"podman": "@podman//:podman"},
)
```

## 3. Host machine setup

- **Linux:** runs natively, no VM setup needed.
- **macOS and Windows:** run once before starting containers:

```bash
bazel run @podman//:setup
bazel run @podman//:podman -- machine init
bazel run @podman//:podman -- machine start
```

## 4. Troubleshooting

- `gvproxy` or `vfkit` missing on macOS: run `bazel run @podman//:setup` so `~/.config/containers/containers.conf` points to Bazel's helper binaries.
- `loader target ... must be executable`: strings starting with `//`, `:`, or `@` are treated as executable `oci_load` targets; pass a registry image string (such as `"docker.io/library/postgres:16"`) for remote images.
- `Invalid container name`: container target names must match `[a-zA-Z0-9][a-zA-Z0-9_.-]*`.
- `Duplicate podman.toolchain`: declare `podman.toolchain(name = "podman", ...)` at most once in the root `MODULE.bazel`.

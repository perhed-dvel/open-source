# build-spec-multi-docker-windows

## Purpose

Build every specification in each listed LabVIEW project inside one Windows Docker container and one LabVIEW process. Each line of `project_paths` is one Windows path and is passed unchanged to [build-spec.ps1](../../scripts/build-spec-docker-windows/build-spec.ps1). `Source\ModuleA\ModuleA.lvproj` is mounted in the container as `C:\workspace\Source\ModuleA\ModuleA.lvproj`. The build specification name is omitted, so `ExecuteBuildSpec` builds every specification in the target.

LabVIEW is started once on port 3363. Version stamping and each build call `LabVIEWCLI` with `-PortNumber 3363`, so they attach to that process. The container exits after the last project, or after the first failed project.

When `major`, `minor`, `patch`, and `build` are all set, that same version is applied to every specification in every project. When any of those four inputs is omitted, each specification keeps the version stored in its project.

[build-spec-all-docker-windows](build-spec-all-docker-windows.md) builds the same projects in a separate container per project.

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **ProjectPaths** (`string`): One Windows path per line, relative to the workspace. For example `Source\ModuleA\ModuleA.lvproj`.
- **MinimumSupportedLVVersion** (`string`): LabVIEW version year for the build.
- **SupportedBitness** (`string`): "32" or "64".

### Optional

- **TargetName** (`string`): Target that contains the build specifications. Default `""` uses My Computer.
- **Major** (`int`): Major version component applied to every specification. Omit to skip version setting.
- **Minor** (`int`): Minor version component applied to every specification. Omit to skip version setting.
- **Patch** (`int`): Patch version component applied to every specification. Omit to skip version setting.
- **Build** (`int`): Build number component applied to every specification. Omit to skip version setting.
- **Commit** (`string`): Commit hash or identifier recorded in every build.
- **DockerImage** (`string`): Docker image name. Default `nationalinstruments/labview`.
- **ImageTag** (`string`): Docker image tag. Default `2026q1-windows`.
- **SkipPullIfPresent** (`bool`): When true, skip docker pull if the image is already present. Default `false`.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `project_paths` | One Windows path per line, relative to the workspace. | |
| `minimum_supported_lv_version` | LabVIEW version year for the build (e.g., "2021", "2026"). | |
| `supported_bitness` | Bitness of the LabVIEW environment ("32" or "64"). | |
| `target_name` | Target that contains the build specifications. Defaults to "My Computer" in helper VI. | |
| `major` | Major version component applied to every specification. Omit to skip version setting. | |
| `minor` | Minor version component applied to every specification. Omit to skip version setting. | |
| `patch` | Patch version component applied to every specification. Omit to skip version setting. | |
| `build` | Build number component applied to every specification. Omit to skip version setting. | |
| `commit` | Commit hash or identifier recorded in every build. | |
| `docker_image` | Docker image name. | nationalinstruments/labview |
| `image_tag` | Docker image tag. | 2026q1-windows |
| `skip_pull_if_present` | If true, skip docker pull when the image is already present. | false |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### GitHub Action

```yaml
- uses: perhed-dvel/open-source/build-spec-multi-docker-windows@v1
  with:
    project_paths: |
      Source\ModuleA\ModuleA.lvproj
      Source\ModuleB\ModuleB.lvproj
    minimum_supported_lv_version: "2026"
    supported_bitness: "64"
    major: 1
    minor: 2
    patch: 0
    build: 15
    commit: ${{ github.sha }}
    docker_image: my-registry/labview
    image_tag: 2026q3-windows
    skip_pull_if_present: true
```

`1.2.0.15` is written into every specification in both projects. Both projects use the LabVIEW process started for the first one.

## Return Codes

- `0` - every project built
- non-zero - the project list was empty, LabVIEW did not listen on port 3363, the image pull failed, or a project build failed

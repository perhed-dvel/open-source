# mass-compile

## Purpose

Mass compile a directory with LabVIEWCLI `MassCompile` inside a Windows LabVIEW container. The host script follows [build-spec-docker-windows](../../build-spec-docker-windows/action.yml): it pulls the image, mounts the workspace at `C:\workspace`, and runs an inner script. The inner script calls `LabVIEWCLI` from `PATH` with `-Headless`.

An Application or Packed Library build stays on [build-spec-docker-windows](../../build-spec-docker-windows/action.yml), which runs `ExecuteBuildSpec`. Point `docker_image` and `image_tag` at the LabVIEW image that already has your dependencies, for example a 2026 Q3 image.

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **MinimumSupportedLVVersion** (`string`): LabVIEW version year for the compile.
- **SupportedBitness** (`string`): "32" or "64".
- **DirectoryToCompile** (`string`): Directory to mass compile, relative to the workspace.

### Optional

- **MassCompileLogFile** (`string`): Log file path, relative to the workspace.
- **NumOfVIsToCache** (`int`): Number of VIs to cache. Values below 0 omit the argument.
- **DockerImage** (`string`): Docker image name. Default `nationalinstruments/labview`.
- **ImageTag** (`string`): Docker image tag. Default `2026q1-windows`.
- **SkipPullIfPresent** (`bool`): When true, skip docker pull if the image is already present. Default `false`.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `minimum_supported_lv_version` | LabVIEW version year for the compile (e.g., "2021", "2026"). | |
| `supported_bitness` | Bitness of the LabVIEW environment ("32" or "64"). | |
| `directory_to_compile` | Directory to mass compile, relative to the workspace. | |
| `mass_compile_log_file` | Optional log file path, relative to the workspace. | |
| `num_vis_to_cache` | Optional number of VIs to cache. Omit to use the LabVIEWCLI default. | |
| `docker_image` | Docker image name. | nationalinstruments/labview |
| `image_tag` | Docker image tag. | 2026q1-windows |
| `skip_pull_if_present` | If true, skip docker pull when the image is already present. | false |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### CLI

```powershell
pwsh -File actions/Invoke-OSAction.ps1 -ActionName mass-compile -ArgsJson '{
  "MinimumSupportedLVVersion": "2026",
  "SupportedBitness": "64",
  "DirectoryToCompile": "Source",
  "DockerImage": "my-registry/labview",
  "ImageTag": "2026q3-windows"
}'
```

### GitHub Action

```yaml
- name: Mass compile
  uses: ni/open-source/mass-compile@v1
  with:
    minimum_supported_lv_version: '2026'
    supported_bitness: '64'
    directory_to_compile: Source
    docker_image: my-registry/labview
    image_tag: 2026q3-windows
    skip_pull_if_present: true
```

## Caller example

Pull requests into `develop` or `main` mass compile, run VI Analyzer, and compare changed VIs. Pushes to `main` and `v*` tags build with `build-spec-docker-windows`. Set `docker_image` and `image_tag` to the 2026 Q3 image. Checkout with `fetch-depth: 0` so the comparison can read the base ref.

```yaml
on:
  pull_request:
    branches: [develop, main]
  push:
    branches: [main]
    tags: ['v*']

jobs:
  verify:
    if: github.event_name == 'pull_request'
    runs-on: [self-hosted, windows]
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: ni/open-source/mass-compile@v1
        with:
          minimum_supported_lv_version: '2026'
          supported_bitness: '64'
          directory_to_compile: Source
          docker_image: my-registry/labview
          image_tag: 2026q3-windows
          skip_pull_if_present: true
      - uses: ni/open-source/run-vi-analyzer@v1
        with:
          minimum_supported_lv_version: '2026'
          supported_bitness: '64'
          config_path: .github/via.viancfg
          docker_image: my-registry/labview
          image_tag: 2026q3-windows
          skip_pull_if_present: true
      - uses: ni/open-source/create-comparison-report@v1
        with:
          minimum_supported_lv_version: '2026'
          supported_bitness: '64'
          base_ref: origin/${{ github.base_ref }}
          docker_image: my-registry/labview
          image_tag: 2026q3-windows
          skip_pull_if_present: true
  build:
    if: github.ref == 'refs/heads/main' || startsWith(github.ref, 'refs/tags/v')
    runs-on: [self-hosted, windows]
    steps:
      - uses: actions/checkout@v4
      - uses: ni/open-source/build-spec-docker-windows@v1
        with:
          minimum_supported_lv_version: '2026'
          supported_bitness: '64'
          project_path: Source/MyProject.lvproj
          build_spec_name: My Application
          docker_image: my-registry/labview
          image_tag: 2026q3-windows
          skip_pull_if_present: true
```

Use a Packed Library spec name instead of `My Application` when the binary is an `.lvlibp`.

## Return Codes

- `0` - mass compile succeeded
- non-zero - invalid input, image pull failure, or LabVIEWCLI `MassCompile` failure

Confirm argument names on the image with `LabVIEWCLI -OperationName MassCompile -Help` if a future LabVIEWCLI build renames them. This action passes `-DirectoryToCompile`, optional `-MassCompileLogFile`, optional `-NumOfVIsToCache`, `-LabVIEWPath`, and `-Headless`.

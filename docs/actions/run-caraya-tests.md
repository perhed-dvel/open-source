# run-caraya-tests

## Purpose

Run Caraya test VIs inside one Windows Docker container and write one JUnit report. The container image must already contain Caraya. Each line of `test_paths` is a Windows path relative to the workspace. A `.vi` line is that VI. A folder line is the `.vi` files directly in that folder, not in subfolders.

The action starts `Caraya CLI.vi` once per VI. The reports are merged into `report_path` on the workspace, so the file remains after the container is removed. The action fails when LabVIEW exits non-zero, a report is missing, or the JUnit report contains a failure or an error.

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **TestPaths** (`string`): One Windows path per line, relative to the workspace. For example `Source\ModuleA\Tests`.
- **MinimumSupportedLVVersion** (`string`): LabVIEW version year for the tests.
- **SupportedBitness** (`string`): "32" or "64".

### Optional

- **ReportPath** (`string`): JUnit report path, relative to the workspace. Default `caraya-junit.xml`.
- **DockerImage** (`string`): Docker image name. Default `nationalinstruments/labview`.
- **ImageTag** (`string`): Docker image tag. Default `2026q1-windows`.
- **SkipPullIfPresent** (`bool`): When true, skip docker pull if the image is already present. Default `false`.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `test_paths` | One Windows path per line, relative to the workspace. A line is a VI or a folder. | |
| `minimum_supported_lv_version` | LabVIEW version year for the tests (e.g., "2021", "2026"). | |
| `supported_bitness` | Bitness of the LabVIEW environment ("32" or "64"). | |
| `report_path` | JUnit report path, relative to the workspace. | caraya-junit.xml |
| `docker_image` | Docker image name. | nationalinstruments/labview |
| `image_tag` | Docker image tag. | 2026q1-windows |
| `skip_pull_if_present` | If true, skip docker pull when the image is already present. | false |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### GitHub Action

```yaml
- uses: perhed-dvel/open-source/run-caraya-tests@v1
  with:
    minimum_supported_lv_version: "2026"
    supported_bitness: "64"
    test_paths: |
      Source\ModuleA\Tests
      Source\ModuleB\Tests\OneTest.vi
    report_path: caraya-junit.xml
    skip_pull_if_present: true
```

`Source\ModuleA\Tests` runs the `.vi` files directly in that folder. `OneTest.vi` runs that VI. Both results are written to `caraya-junit.xml`.

## Return Codes

- `0` - every VI ran and the JUnit report contains no failures or errors
- non-zero - a path was missing, Caraya is not in the image, LabVIEW failed, or the report contains a failure or an error

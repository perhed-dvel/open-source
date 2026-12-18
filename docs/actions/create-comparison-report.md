# create-comparison-report

## Purpose

Compare VIs changed between a base ref and `HEAD` with LabVIEWCLI `CreateComparisonReport` inside a Windows LabVIEW container. The changed `.vi`, `.ctl`, and `.vit` files come from [list-changed-files](list-changed-files.md), which runs git on the host because the container does not have the checkout history. The inner script calls `LabVIEWCLI` from `PATH` with `-Headless`.

For each modified `.vi`, `.ctl`, or `.vit`, the base revision is checked out as `vi1` so its relative subVI paths still resolve, and the working copy is `vi2`. The report type defaults to `HTMLSingleFile`. `-d` compares the VI without dependencies. Added and deleted files are listed and not compared. A difference does not fail the action unless `fail_on_difference` is true. A non-zero LabVIEWCLI exit does fail the action.

The host script appends a markdown summary to the job summary. The composite action uploads the HTML directory as `vi-comparison-reports` for 7 days. Callers need `fetch-depth: 0`.

A caller pipeline for pull requests, `main`, and tags is in [mass-compile](mass-compile.md#caller-example).

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **MinimumSupportedLVVersion** (`string`): LabVIEW version year for the comparison.
- **SupportedBitness** (`string`): "32" or "64".
- **BaseRef** (`string`): Git ref compared against `HEAD`, for example `origin/develop`.

### Optional

- **ReportDirectory** (`string`): Directory that receives one HTML file per VI. Default `comparison-reports`.
- **ReportType** (`string`): Passed as `-reportType`. Default `HTMLSingleFile`.
- **FailOnDifference** (`bool`): When true, fail if a report contains differences. Default `false`.
- **DockerImage** (`string`): Docker image name. Default `nationalinstruments/labview`.
- **ImageTag** (`string`): Docker image tag. Default `2026q1-windows`.
- **SkipPullIfPresent** (`bool`): When true, skip docker pull if the image is already present. Default `false`.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `minimum_supported_lv_version` | LabVIEW version year for the comparison (e.g., "2021", "2026"). | |
| `supported_bitness` | Bitness of the LabVIEW environment ("32" or "64"). | |
| `base_ref` | Git ref compared against HEAD for changed VIs. Callers need fetch-depth 0. | |
| `report_directory` | Directory, relative to the workspace, that receives one HTML report per VI. | comparison-reports |
| `report_type` | CreateComparisonReport -reportType value. | HTMLSingleFile |
| `fail_on_difference` | If true, fail the action when a report contains differences. | false |
| `docker_image` | Docker image name. | nationalinstruments/labview |
| `image_tag` | Docker image tag. | 2026q1-windows |
| `skip_pull_if_present` | If true, skip docker pull when the image is already present. | false |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### CLI

```powershell
pwsh -File actions/Invoke-OSAction.ps1 -ActionName create-comparison-report -ArgsJson '{
  "MinimumSupportedLVVersion": "2026",
  "SupportedBitness": "64",
  "BaseRef": "origin/develop",
  "ImageTag": "2026q3-windows"
}'
```

### GitHub Action

```yaml
- uses: actions/checkout@v4
  with:
    fetch-depth: 0
- name: VI diff
  uses: ni/open-source/create-comparison-report@v1
  with:
    minimum_supported_lv_version: '2026'
    supported_bitness: '64'
    base_ref: origin/${{ github.base_ref }}
    docker_image: my-registry/labview
    image_tag: 2026q3-windows
    skip_pull_if_present: true
```

## Return Codes

- `0` - comparisons finished, or no modified VIs were found
- non-zero - git diff failed, image pull failed, LabVIEWCLI failed, a report was missing, or `fail_on_difference` found differences

`-LabVIEWPath` and `-Headless` are passed with the documented `CreateComparisonReport` arguments. If `CreateComparisonReport -Help` on the image rejects either flag, drop only the rejected flag in `scripts/create-comparison-report/ComparisonReportArgs.ps1`.

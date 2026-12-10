# run-vi-analyzer

## Purpose

Run VI Analyzer with LabVIEWCLI `RunVIAnalyzer` inside a Windows LabVIEW container. The host script follows [build-spec-docker-windows](../../build-spec-docker-windows/action.yml). The inner script calls `LabVIEWCLI` from `PATH` with `-ReportSaveType HTML` and `-Headless`.

After the container exits, the host script reads `vi-analyzer-report.htm` and appends a markdown summary to the job summary. The composite action uploads the HTML as the `vi-analyzer-report` artifact for 7 days. The job page shows the markdown summary. It does not render the HTML file. [via-lv-docker](via-lv-docker.md) is unchanged and still targets the Linux image.

A caller pipeline that also mass compiles, compares VIs, and builds is in [mass-compile](mass-compile.md#caller-example).

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **MinimumSupportedLVVersion** (`string`): LabVIEW version year for the analysis.
- **SupportedBitness** (`string`): "32" or "64".
- **ConfigPath** (`string`): VI Analyzer configuration file, relative to the workspace.

### Optional

- **ReportPath** (`string`): HTML report path, relative to the workspace. Default `vi-analyzer-report.htm`.
- **DockerImage** (`string`): Docker image name. Default `nationalinstruments/labview`.
- **ImageTag** (`string`): Docker image tag. Default `2026q1-windows`.
- **SkipPullIfPresent** (`bool`): When true, skip docker pull if the image is already present. Default `false`.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `minimum_supported_lv_version` | LabVIEW version year for the analysis (e.g., "2021", "2026"). | |
| `supported_bitness` | Bitness of the LabVIEW environment ("32" or "64"). | |
| `config_path` | Path to the VI Analyzer configuration file, relative to the workspace. | |
| `report_path` | HTML report path, relative to the workspace. | vi-analyzer-report.htm |
| `docker_image` | Docker image name. | nationalinstruments/labview |
| `image_tag` | Docker image tag. | 2026q1-windows |
| `skip_pull_if_present` | If true, skip docker pull when the image is already present. | false |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### CLI

```powershell
pwsh -File actions/Invoke-OSAction.ps1 -ActionName run-vi-analyzer -ArgsJson '{
  "MinimumSupportedLVVersion": "2026",
  "SupportedBitness": "64",
  "ConfigPath": ".github/via.viancfg",
  "ImageTag": "2026q3-windows"
}'
```

### GitHub Action

```yaml
- name: VI Analyzer
  uses: ni/open-source/run-vi-analyzer@v1
  with:
    minimum_supported_lv_version: '2026'
    supported_bitness: '64'
    config_path: .github/via.viancfg
    docker_image: my-registry/labview
    image_tag: 2026q3-windows
    skip_pull_if_present: true
```

## Return Codes

- `0` - VI Analyzer succeeded and wrote the HTML report
- non-zero - invalid input, image pull failure, LabVIEWCLI failure, or a missing report

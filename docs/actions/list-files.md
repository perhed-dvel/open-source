# list-files

## Purpose

List files under a directory. The scan is recursive and paths are relative to the workspace. A missing directory, or a directory outside the workspace, fails the action. An empty result succeeds.

`extensions` is an optional comma-separated list. `vi`, `.vi`, and `.VI` all match. An empty value returns every file. Matching is case-insensitive. Files under a `.git` directory are omitted.

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **Directory** (`string`): Directory to scan, relative to the workspace.

### Optional

- **Extensions** (`string`): Comma-separated extensions such as `.vi,.ctl`. A leading dot is optional. Empty includes every file.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `directory` | Directory to scan, relative to the workspace. | |
| `extensions` | Comma-separated extensions such as .vi,.ctl. A leading dot is optional. Empty includes every file. | |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### GitHub Action

```yaml
- id: vis
  uses: perhed-dvel/open-source/list-files@v1
  with:
    directory: src
    extensions: .vi,.ctl
- uses: perhed-dvel/open-source/run-caraya-tests@v1
  with:
    minimum_supported_lv_version: "2026"
    supported_bitness: "64"
    test_paths: ${{ steps.vis.outputs.files }}
```

## Outputs

- `files` - files under the directory, one workspace-relative path per line
- `count` - number of files under the directory

## Return Codes

- `0` - the scan completed, including when no files matched
- non-zero - the directory is missing or outside the workspace

# zip-folder

## Purpose

Zip a folder recursively. `source_directory` is relative to the workspace, for example `Source/ModuleA`. `destination_path` is the zip file. A relative destination is resolved from the workspace, and an absolute destination is used as given.

When the destination does not end in `.zip`, `.zip` is appended. When the destination is an existing directory, the archive is named after the source folder and placed inside that directory. An existing zip file is replaced. The archive contains the files and subfolders of the source folder, with paths relative to that folder.

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **SourceDirectory** (`string`): Folder to zip, relative to the workspace. For example `Source/ModuleA`.
- **DestinationPath** (`string`): Zip file path. Relative paths are resolved from the workspace. Absolute paths are used as given.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `source_directory` | Folder to zip, relative to the workspace. | |
| `destination_path` | Zip file path. Relative paths are resolved from the workspace. Absolute paths are used as given. | |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### GitHub Action

```yaml
- uses: perhed-dvel/open-source/zip-folder@v1
  with:
    source_directory: Source/ModuleA
    destination_path: artifacts/ModuleA.zip
```

`D:\drops\ModuleA.zip` is an absolute destination. `D:\drops` writes `D:\drops\ModuleA.zip` when that directory already exists.

## Return Codes

- `0` - the zip file was created
- non-zero - the source is missing, absolute, or outside the workspace, or the destination is inside the source folder

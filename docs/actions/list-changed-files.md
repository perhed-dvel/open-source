# list-changed-files

## Purpose

List files changed between a base ref and `HEAD`. The action runs `git diff --name-status <base_ref>...HEAD` on the runner. Callers need `fetch-depth: 0`. A missing or unfetched `base_ref` fails the action. An empty result succeeds.

`extensions` is an optional comma-separated list. `vi`, `.vi`, and `.VI` all match. An empty value returns every changed file. Matching is case-insensitive.

The result has five lists. `files` contains the paths that exist at `HEAD`: added files, modified files, and the new path of a rename or copy. `added` and `deleted` are separate. `modified` is one `headPath` and `basePath` pair per line, separated by a tab, so a rename keeps the path in the base ref. `count` is the number of `files` paths. [create-comparison-report](create-comparison-report.md) uses this list for `.vi`, `.ctl`, and `.vit`.

`lvlibs` is independent of `extensions`. A library is included when its own file changed, or when its XML lists a changed path, including a deleted member and the old path of a rename. Member URLs follow the LabVIEW convention and are resolved from the library file itself, so `../<name>` is the file beside it. Friends List entries are not members. A library that lists a changed child library file is included, because that file is one of its members. `include_parent_lvlibs` adds a further walk: when only a nested member changed, libraries that list the affected child library are included too, and the walk continues upward. Leave it false when a packed-library build spec excludes dependent libraries.

## Parameters

Common parameters are described in [Common parameters](../common-parameters.md).

### Required

- **BaseRef** (`string`): Git ref compared against `HEAD`. For example `origin/develop`.

### Optional

- **Extensions** (`string`): Comma-separated extensions such as `.vi,.ctl`. A leading dot is optional. Empty includes every changed file.
- **IncludeParentLvlibs** (`bool`): When true, also return a library that lists an affected child library. Default `false`.

### GitHub Action inputs

| Input | Description | Default |
| --- | --- | --- |
| `base_ref` | Git ref compared against HEAD for changed files. Callers need fetch-depth 0. | |
| `extensions` | Comma-separated extensions such as .vi,.ctl. A leading dot is optional. Empty includes every changed file. | |
| `include_parent_lvlibs` | If true, also return a library that lists an affected child library. | false |
| `working_directory` | Working directory where the action will run. | |
| `log_level` | Verbosity level (ERROR, WARN, INFO, DEBUG). | INFO |
| `dry_run` | If true, simulate the action without side effects. | false |

## Examples

### GitHub Action

```yaml
- id: changed
  uses: perhed-dvel/open-source/list-changed-files@v1
  with:
    base_ref: origin/${{ github.base_ref }}
    extensions: .vi,.ctl
- uses: perhed-dvel/open-source/run-caraya-tests@v1
  with:
    minimum_supported_lv_version: "2026"
    supported_bitness: "64"
    test_paths: ${{ steps.changed.outputs.files }}
```

## Outputs

- `files` - changed files that exist at `HEAD`, one workspace-relative path per line
- `added` - added files, one path per line
- `modified` - modified files, one head path and base path per line, separated by a tab
- `deleted` - deleted files, one path per line
- `count` - number of changed files that exist at `HEAD`
- `lvlibs` - libraries whose own file or a listed member changed, one workspace-relative path per line

## Return Codes

- `0` - the diff completed, including when no files changed
- non-zero - `base_ref` is missing or git diff failed

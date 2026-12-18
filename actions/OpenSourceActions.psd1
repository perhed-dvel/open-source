@{
  RootModule            = 'OpenSourceActions.psm1'
  ModuleVersion         = '1.9.0'
  GUID                  = '8c0a64c5-6a52-4d7e-9f74-8f79f21f1b2c'
  Author                = 'LabVIEW Community CI/CD'
  CompanyName           = 'LabVIEW Community'
  Copyright             = '(c) 2025 LabVIEW Community'
  Description           = 'Unified dispatcher adapters for open-source'
  PowerShellVersion     = '7.0'
  CompatiblePSEditions  = @('Core')

  FunctionsToExport = @(
    'Invoke-ActivateLabview'
    'Invoke-AddTokenToLabVIEW'
    'Invoke-ApplyVIPC'
    'Invoke-Build'
    'Invoke-BuildLvlibp'
    'Invoke-BuildSpecAllDockerWindows'
    'Invoke-BuildSpecDockerLinux'
    'Invoke-BuildSpecDockerWindows'
    'Invoke-BuildSpecGithubHostedWindows'
    'Invoke-BuildSpecMultiDockerWindows'
    'Invoke-BuildViPackage'
    'Invoke-BuildVipDockerLinux'
    'Invoke-CloseLabVIEW'
    'Invoke-ConfigureLabview'
    'Invoke-CreateComparisonReport'
    'Invoke-GenerateReleaseNotes'
    'Invoke-GenerateSbom'
    'Invoke-ListChangedFiles'
    'Invoke-ListFiles'
    'Invoke-MassCompile'
    'Invoke-MissingInProject'
    'Invoke-ModifyVIPBDisplayInfo'
    'Invoke-PrepareLabVIEWSource'
    'Invoke-RefreshVipmLock'
    'Invoke-RenameFile'
    'Invoke-RestoreSetupLVSource'
    'Invoke-RevertDevelopmentMode'
    'Invoke-RunCarayaTests'
    'Invoke-RunPesterTests'
    'Invoke-RunUnitTests'
    'Invoke-RunViAnalyzer'
    'Invoke-SetDevelopmentMode'
    'Invoke-SetupLabview'
    'Invoke-SetupLunit'
    'Invoke-SetupNipm'
    'Invoke-UpdateVipmDependencies'
    'Invoke-ViaLvDocker'
    'Invoke-ZipFolder'
  )

  PrivateData = @{
    PSData = @{
      ReleaseNotes = @(
        '1.0.0 - Initial release: adapters for apply-vipc, build-lvlibp, missing-in-project, run-unit-tests; Format-UnitTestReport helper; discovery flags; DryRun; cross-platform g-cli support.'
        '1.1.0 - Add generate-sbom adapter: minimal CycloneDX SBOM generation via vipm sbom, assuming VIPM is already installed/activated on the runner.'
        '1.1.1 - Fix Invoke-GenerateSbom dispatcher DryRun compatibility with aliases and optional product metadata; make update-vipm-dependencies fail when a package cannot be resolved or updated.'
        '1.3.0 - Add Windows-container LabVIEWCLI actions: mass-compile, run-vi-analyzer, and create-comparison-report.'
        '1.4.0 - Add build-spec-all-docker-windows. One version is applied to every specification in every listed project.'
        '1.5.0 - Add build-spec-multi-docker-windows. One container and one LabVIEW process build every listed project.'
        '1.6.0 - Add zip-folder. Zip a workspace folder recursively to a relative or absolute path.'
        '1.7.0 - Add run-caraya-tests. Run Caraya VIs in one Windows container and write a JUnit report.'
        '1.8.0 - Add list-changed-files. List files changed since a base ref, with an optional extension filter and the libraries whose members changed.'
        '1.9.0 - Add list-files. List files under a directory, with an optional extension filter.'
      )
    }
  }
}

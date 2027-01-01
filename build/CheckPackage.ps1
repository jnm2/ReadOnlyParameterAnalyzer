# Checks the package that `dotnet pack` has created, by using it with every supported .NET SDK. GitHub's Windows image has all of
# these SDKs. To run this on your own computer, install them and use `pwsh build/CheckPackage.ps1`.

$ErrorActionPreference = 'Stop'
$name = 'Instrumental.ReadOnlyParameterAnalyzer'
$package = Get-Item "$PSScriptRoot/../src/$name.Package/bin/Release/*.nupkg"

# Nothing else would fail if a build was added to the analyzer, but forgotten in the package.
$frameworks = dotnet msbuild "$PSScriptRoot/../src/$name.BuildTime" -getProperty:TargetFrameworks
$expected = foreach ($framework in $frameworks.Split(';')) {
    $folder = "analyzers/dotnet/$($framework.Split('-')[1])/cs"
    "$folder/$name.BuildTime.dll"
    "$folder/$name.Ide.dll"
}
$actual = [IO.Compression.ZipFile]::OpenRead($package).Entries.FullName -like 'analyzers/*'
'The package contains:', $actual
if (Compare-Object $expected $actual) { throw "It should contain exactly these analyzers:`n$($expected -join "`n")" }

# Creates a project that uses the package with the newest SDK in the band that starts with the given version.
function New-Project($sdk) {
    $directory = Join-Path ([IO.Path]::GetTempPath()) "CheckPackage/$sdk"
    Remove-Item $directory -Recurse -Force -ErrorAction Ignore
    Set-Location (New-Item $directory -ItemType Directory)

    Set-Content global.json "{ `"sdk`": { `"version`": `"$sdk`", `"rollForward`": `"latestPatch`" } }"
    "SDK $(dotnet --version)"
    if ($LASTEXITCODE) { throw "SDK $($sdk -replace '00$', 'xx') is not installed." }

    # The package gets a folder of its own, because the shared one may contain an older package with the same version.
    Set-Content Example.csproj @"
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>netstandard2.0</TargetFramework>
    <RestoreAdditionalProjectSources>$($package.DirectoryName)</RestoreAdditionalProjectSources>
    <RestorePackagesPath>obj/packages</RestorePackagesPath>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="$name" Version="$($package.BaseName.Substring($name.Length + 1))" />
  </ItemGroup>
  <Target Name="ShowAnalyzers" BeforeTargets="CoreCompile">
    <Message Importance="high" Text="Analyzer: %(Analyzer.FullPath)" />
  </Target>
</Project>
"@
    Set-Content Example.cs @"
using Instrumental.Annotations;
public struct Counter { public int Count; public int Next() => ++Count; }
public static class Example
{
    public static int Allowed([ReadOnly] Counter p) => p.Count;
    public static int Reported([ReadOnly] Counter p) => p.Next(); // This is line 6.
}
"@
}

# Builds the project, and compares everything that is reported and the version of Roslyn that the loaded analyzer was built against.
function Assert-Build($expected) {
    $output = dotnet build
    $roslyn = foreach ($match in ($output | Select-String "Analyzer: (.*\\$name\..*)").Matches) {
        $references = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes($match.Groups[1])).GetReferencedAssemblies()
        ($references | Where-Object Name -eq 'Microsoft.CodeAnalysis').Version.ToString(2)
    }
    $reports = foreach ($match in ($output | Select-String '(?:Example\.cs\((\d+),.*)?(?:warning|error) (\w*) ?:').Matches) {
        $match.Groups[2].Value + ($match.Groups[1].Success ? " in line $($match.Groups[1])" : '')
    }

    $actual = "Analyzer: $(($roslyn | Select-Object -Unique) ?? 'none'). Reports: $(($reports | Select-Object -Unique) ?? 'none')."
    "  $actual"
    if ($actual -ne $expected) { $output; throw "This was expected instead: $expected" }
}

# These are the supported SDK bands on https://learn.microsoft.com/dotnet/core/porting/versioning-sdk-msbuild-vs#lifecycle.
New-Project 10.0.100
Assert-Build 'Analyzer: 5.0. Reports: IRP0001 in line 6.'
dotnet format analyzers --severity error
Assert-Build 'Analyzer: 5.0. Reports: none.'

New-Project 10.0.400
Assert-Build 'Analyzer: 5.0. Reports: IRP0001 in line 6.'

New-Project 11.0.100
Assert-Build 'Analyzer: 5.12. Reports: IRP0001 in line 6.'

# An SDK that is too old has to say that the analyzer is missing.
New-Project 9.0.300
Assert-Build 'Analyzer: none. Reports: IRP1001.'

<#
.SYNOPSIS
    Publie une version de Teacher Story (issue #1094). Procedure : RELEASING.md.

.DESCRIPTION
    Execute en local (les minutes GitHub Actions du depot prive ne sont pas
    disponibles), avec l'authentification gh de la machine : aucun jeton a creer.

      1. Controles : sur main, arbre propre, a jour avec origin/main ; version
         jamais publiee ni taguee.
      2. Au3Check du jeu et du launcher, suite de tests en x86 et en x64.
      3. Build (tools\build_release.ps1) et controle qu'aucune source n'est dans
         le paquet.
      4. Avec -DryRun : arret ici, rien n'est publie.
      5. Confirmation, puis :
         - tag annote vX.Y.Z (message = notes de version) pousse sur origin ;
         - release PRIVEE vX.Y.Z (ce depot) : paquet + scripts fusionnes, qui
           donnent les lignes des erreurs fatales. Ces scripts SONT le code
           source : ils ne vont jamais ailleurs ;
         - release PUBLIQUE vX.Y.Z (TeacherStory-releases) : paquet, empreinte,
           latest.json, et rien d'autre. Point de non-retour : le launcher des
           joueurs la voit aussitot ;
         - verification du manifest publie.

    Notes de version : -Notes, sinon titres des PR mergees depuis la version
    precedente (corps des commits de merge GitHub), sinon texte par defaut.
    Sans -NotesEn / -NotesEs, les joueurs de ces langues voient les memes notes.

.PARAMETER Version
    Numero de version x.y.z, superieur a toutes les versions publiees.

.PARAMETER Notes
    Notes affichees par le launcher (texte libre, retours a la ligne admis).

.PARAMETER NotesEn
    Notes affichees aux joueurs en anglais.

.PARAMETER NotesEs
    Notes affichees aux joueurs en espagnol.

.PARAMETER DryRun
    Tout construire et controler, sans rien publier ni taguer.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools\publish_release.ps1 -Version 0.1.0 -DryRun

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools\publish_release.ps1 -Version 0.1.0 -Notes "Premiere version publique."
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,

    [string]$Notes = '',

    [string]$NotesEn = '',

    [string]$NotesEs = '',

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
# Sorties de git / gh lues en UTF-8 (titres de PR accentues).
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$PrivateRepo = 'TommyDDR/TeacherStory'
$PublicRepo = 'TommyDDR/TeacherStory-releases'
$Tag = "v$Version"

function Fail([string]$Message) {
    throw "publish_release : $Message"
}

function Step([string]$Message) {
    Write-Host ''
    Write-Host "== $Message"
}

# Commande native : renvoie ses lignes de sortie (stderr compris) et pose
# $script:NativeExitCode. $ErrorActionPreference repasse a Continue le temps de
# l'appel : sous Windows PowerShell 5.1, une ligne ecrite sur stderr redirige
# leverait sinon une exception (git fetch y ecrit sa progression, gh ses
# "not found" attendus).
$script:NativeExitCode = 0
function Invoke-NativeRaw([string]$FilePath, [string[]]$Arguments) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $FilePath @Arguments 2>&1
        $script:NativeExitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previous
    }
    return @($output | ForEach-Object { "$_" })
}

# Idem, mais echec si le code de retour n'est pas 0.
function Invoke-Native([string]$FilePath, [string[]]$Arguments) {
    $output = Invoke-NativeRaw $FilePath $Arguments
    if ($script:NativeExitCode -ne 0) {
        Fail "$FilePath $($Arguments -join ' ') : code $($script:NativeExitCode)`n$($output -join "`n")"
    }
    return $output
}

function Find-AutoItDir {
    foreach ($candidate in @("${env:ProgramFiles(x86)}\AutoIt3", "$env:ProgramFiles\AutoIt3")) {
        if (Test-Path (Join-Path $candidate 'AutoIt3.exe')) {
            return $candidate
        }
    }
    Fail 'AutoIt introuvable.'
}

# Lance la suite de tests avec $Interpreter (x86 ou x64), fenetre masquee et
# erreurs fatales sur la sortie standard. Echec si tous les tests ne passent pas.
function Invoke-TestSuite([string]$Interpreter) {
    $log = Join-Path $env:TEMP "teacherstory_publish_tests_$([System.IO.Path]::GetFileNameWithoutExtension($Interpreter)).txt"
    $process = Start-Process -FilePath $Interpreter -ArgumentList @('/ErrorStdOut', 'run_all.au3') `
        -WorkingDirectory (Join-Path $RepoRoot 'tests') -WindowStyle Hidden -PassThru -RedirectStandardOutput $log
    $null = $process.Handle
    if (-not $process.WaitForExit(600000)) {
        Stop-Process -Id $process.Id -Force
        Fail "suite de tests ($Interpreter) : delai depasse."
    }
    $output = [System.IO.File]::ReadAllText($log, $Utf8NoBom)
    $summary = ($output -split "`r?`n" | Where-Object { $_ -match 'OK\)' } | Select-Object -Last 1)
    if ($process.ExitCode -ne 0 -or $output -notmatch 'TOUS LES TESTS PASSENT') {
        Fail "suite de tests ($([System.IO.Path]::GetFileName($Interpreter))) en echec : $summary (voir $log)"
    }
    Write-Host "$([System.IO.Path]::GetFileName($Interpreter)) : $summary"
}

function Invoke-Au3Check([string]$Au3Check, [string]$Directory, [string]$Script) {
    Push-Location $Directory
    try {
        $output = & $Au3Check -q $Script 2>&1 | Out-String
    } finally {
        Pop-Location
    }
    if ($output -match ':\s*error:') {
        Fail "Au3Check signale des erreurs dans $Script :`n$output"
    }
    Write-Host "Au3Check $Script : aucune erreur"
}

# ---------------------------------------------------------------------------
Step "Teacher Story $Version$(if ($DryRun) { ' (essai a blanc)' })"
Set-Location $RepoRoot

Step 'Controles du depot'
Invoke-Native git @('fetch', '--quiet', '--tags', 'origin') | Out-Null
$branch = (Invoke-Native git @('rev-parse', '--abbrev-ref', 'HEAD') | Out-String).Trim()
$dirty = (Invoke-Native git @('status', '--porcelain', '--untracked-files=no') | Out-String).Trim()
if (-not $DryRun) {
    if ($branch -ne 'main') {
        Fail "branche courante '$branch' : une version se publie depuis main."
    }
    if ($dirty -ne '') {
        Fail "modifications non commitees : une version se publie depuis un arbre propre."
    }
    $head = (Invoke-Native git @('rev-parse', 'HEAD') | Out-String).Trim()
    $remote = (Invoke-Native git @('rev-parse', 'origin/main') | Out-String).Trim()
    if ($head -ne $remote) {
        Fail 'main differe de origin/main : faire git pull (ou pousser) avant de publier.'
    }
} elseif ($branch -ne 'main' -or $dirty -ne '') {
    Write-Host "Essai a blanc depuis '$branch'$(if ($dirty -ne '') { ' avec des modifications non commitees' }) : refuse en publication reelle."
}
Invoke-NativeRaw git @('rev-parse', '--verify', '--quiet', "refs/tags/$Tag") | Out-Null
if ($script:NativeExitCode -eq 0) {
    Fail "le tag $Tag existe deja : une version ne se republie jamais."
}
Invoke-NativeRaw gh @('release', 'view', $Tag, '--repo', $PublicRepo) | Out-Null
if ($script:NativeExitCode -eq 0) {
    Fail "la version $Tag est deja publiee sur $PublicRepo."
}
$publishedTags = @(Invoke-Native gh @('release', 'list', '--repo', $PublicRepo, '--limit', '100', '--json', 'tagName', '--jq', '.[].tagName'))
foreach ($publishedTag in $publishedTags) {
    if ($publishedTag -match '^v(\d+)\.(\d+)\.(\d+)$') {
        $current = [version]"$($Matches[1]).$($Matches[2]).$($Matches[3])"
        if ([version]$Version -le $current) {
            Fail "la version $Version n'est pas superieure a la version publiee $publishedTag."
        }
    }
}

Step 'Notes de version'
if ($Notes.Trim() -eq '') {
    $previous = (Invoke-NativeRaw git @('describe', '--tags', '--abbrev=0', '--match', 'v*', 'HEAD') | Out-String).Trim()
    if ($script:NativeExitCode -eq 0 -and $previous -ne '') {
        $titles = @(Invoke-Native git @('log', "$previous..HEAD", '--merges', '--format=%b') |
            Where-Object { "$_".Trim() -ne '' } | ForEach-Object { '- ' + "$_".Trim() })
        $Notes = $titles -join "`n"
    }
    if ($Notes.Trim() -eq '') {
        $Notes = 'Premiere version publique de Teacher Story.'
    }
}
$Notes = $Notes.Replace("`r`n", "`n").Trim()
$NotesFile = Join-Path $env:TEMP "teacherstory_notes_$Version.md"
[System.IO.File]::WriteAllText($NotesFile, $Notes + "`n", $Utf8NoBom)
Write-Host $Notes
if ($NotesEn.Trim() -eq '' -or $NotesEs.Trim() -eq '') {
    Write-Host 'Notes non traduites (-NotesEn, -NotesEs) : les joueurs de ces langues verront celles-ci.'
}

Step 'Au3Check et tests'
$AutoIt = Find-AutoItDir
$Au3Check = Join-Path $AutoIt 'Au3Check.exe'
Invoke-Au3Check $Au3Check (Join-Path $RepoRoot 'src') 'main.au3'
Invoke-Au3Check $Au3Check (Join-Path $RepoRoot 'launcher') 'Launcher.au3'
Invoke-TestSuite (Join-Path $AutoIt 'AutoIt3.exe')
Invoke-TestSuite (Join-Path $AutoIt 'AutoIt3_x64.exe')

Step 'Build'
& (Join-Path $PSScriptRoot 'build_release.ps1') -Version $Version -Notes $Notes -NotesEn $NotesEn -NotesEs $NotesEs
$Zip = Join-Path $RepoRoot "dist\TeacherStory-$Version.zip"
$Sha = "$Zip.sha256"
$Manifest = Join-Path $RepoRoot 'dist\latest.json'
$GameScript = Join-Path $RepoRoot "build\stripped\TeacherStory-$Version-stripped.au3"
$LauncherScript = Join-Path $RepoRoot "build\stripped\TeacherStory-$Version-launcher-stripped.au3"
foreach ($file in @($Zip, $Sha, $Manifest, $GameScript, $LauncherScript)) {
    if (-not (Test-Path -LiteralPath $file)) {
        Fail "sortie du build absente : $file"
    }
}

Step 'Controle du paquet (aucune source)'
$entries = @(Invoke-Native (Join-Path $env:SystemRoot 'System32\tar.exe') @('-t', '-f', $Zip))
$sources = @($entries | Where-Object { $_ -match '\.(au3|ps1|py|md|bat|cmd|yml)$' })
if ($sources.Count -gt 0) {
    Fail ("fichiers sources dans le paquet : " + ($sources -join ', '))
}
Write-Host "Paquet sans source : $($entries.Count) entrees."

if ($DryRun) {
    Step 'Essai a blanc termine : rien n''a ete publie'
    Write-Host "Paquet   : $Zip"
    Write-Host "Manifest : $Manifest (URL publique, inutilisable en local)"
    exit 0
}

Step 'Confirmation'
Write-Host "Publier Teacher Story $Version ? Les joueurs se verront proposer la mise a jour des la fin du script."
$answer = Read-Host 'Taper la version pour confirmer'
if ($answer.Trim() -ne $Version) {
    Fail 'publication annulee.'
}

Step "Tag $Tag"
Invoke-Native git @('tag', '-a', $Tag, '-F', $NotesFile) | Out-Null
Invoke-Native git @('push', 'origin', $Tag) | Out-Null

Step 'Release privee (paquet et scripts fusionnes)'
Invoke-Native gh @('release', 'create', $Tag, '--repo', $PrivateRepo, '--verify-tag',
    '--title', "Teacher Story $Version", '--notes-file', $NotesFile,
    $Zip, $GameScript, $LauncherScript) | Out-Null

Step 'Release publique (paquet, empreinte, manifest)'
Invoke-Native gh @('release', 'create', $Tag, '--repo', $PublicRepo, '--latest',
    '--title', "Teacher Story $Version", '--notes-file', $NotesFile,
    $Zip, $Sha, $Manifest) | Out-Null

Step 'Verification du manifest publie'
# La redirection /releases/latest/ de GitHub peut encore viser la release
# precedente quelques secondes apres la creation : on relit le manifest
# plusieurs fois avant de conclure a un echec.
$LatestManifestUrl = "https://github.com/$PublicRepo/releases/latest/download/latest.json"
$TagManifestUrl = "https://github.com/$PublicRepo/releases/download/$Tag/latest.json"
$ManifestAttempts = 12
$ManifestDelaySeconds = 5
$publishedVersion = ''
for ($attempt = 1; $attempt -le $ManifestAttempts; $attempt++) {
    Start-Sleep -Seconds $ManifestDelaySeconds
    try {
        $publishedManifest = Invoke-RestMethod -Uri $LatestManifestUrl
        $publishedVersion = "$($publishedManifest.version)"
    } catch {
        $publishedVersion = "erreur : $($_.Exception.Message)"
    }
    if ($publishedVersion -eq $Version) {
        break
    }
    Write-Host "Essai $attempt/$ManifestAttempts : latest.json annonce encore '$publishedVersion'."
}
if ($publishedVersion -ne $Version) {
    Fail ("latest.json publie annonce '$publishedVersion' au lieu de '$Version' apres " +
        "$($ManifestAttempts * $ManifestDelaySeconds) s. Manifest du tag : $TagManifestUrl")
}
Write-Host "Teacher Story $Version publie : $($publishedManifest.url)"

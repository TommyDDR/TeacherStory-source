<#
.SYNOPSIS
    Verifie que chaque fichier de assets\ est utilise par le jeu (issue #1399).

.DESCRIPTION
    Le paquet de release copie assets\ en entier : un fichier jamais charge
    (copie, ancienne version, planche de travail, essai) partirait chez les
    joueurs et dans chaque zip de mise a jour. Ce script liste les fichiers de
    assets\ que rien ne reference et sort en erreur (code 1) s'il y en a.

    Texte examine : les .au3 de src\ (commentaires retires : un nom cite dans un
    commentaire n'est pas une utilisation) et les fichiers de lang\.

    Un fichier compte comme utilise si l'une de ces conditions est vraie :
      1. son chemin relatif a assets\ apparait dans le texte
         ("assets/images/hud/hud.png", 'images/skills/active/x.png' du seed...) ;
      2. son nom apparait ET son dossier aussi : chemin assemble a partir d'un
         dossier et d'un nom ($COLLECTION_ITEM_ASSET_DIR & asset du seed,
         $CFG_SPRITE_DIR & "bonjour-FR.png"...). Un fichier homonyme range dans
         un sous-dossier jamais cite (orig\, old\...) n'est donc pas couvert ;
      3. son chemin correspond a un motif de $DynamicPatterns : nom construit
         par le code (numero, cle de chapeau...). Un nouveau chemin de ce genre
         s'ajoute a cette liste, avec la fonction qui le construit.

    Comparaisons insensibles a la casse (systeme de fichiers Windows).

.PARAMETER RepoRoot
    Racine du depot (par defaut : le parent du dossier de ce script).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools\check_assets.ps1
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

if ($RepoRoot -eq '') {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
}
$AssetsDir = Join-Path $RepoRoot 'assets'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

# Fichiers de assets\ hors jeu : notes du depot (retirees du paquet par
# build_release.ps1) et licence des ressources (livree, lue par les joueurs).
$IgnoredFiles = @('LICENSE.txt')
$IgnoredExtensions = @('.md')

# Chemins construits par le code (relatifs a assets\, en minuscules).
$DynamicPatterns = @(
    # Planches des assistants : AssistantComposit (assistants/<nom>/<nom>.png).
    '^images/assistants/([a-z]+)/\1\.png$',
    # Feuilles de James coiffees / fatiguees : HatsModel (james[_<cle>][_fatigue].png).
    '^images/james/james_[a-z0-9_]+\.png$',
    # Icones de l'encart Chapeaux : main.au3, boucle sur $HATS_ICON_COUNT (hatN.png).
    '^images/hats/hat\d+\.png$',
    # Grades du site : main.au3 (gradeN.png).
    '^images/www/grades/grade\d+\.png$',
    # Icones de difficulte : main.au3 (diffN.png).
    '^images/www/icons/diff\d+\.png$',
    # Icones de volume Musique / Sons : main.au3 (volN.png).
    '^images/www/vol\d+\.png$',
    # Passifs : main.au3 (skills/passive/N.png).
    '^images/skills/passive/\d+\.png$',
    # Dessins d'enfants : KidsDrawing, liste du dossier $KIDS_DRAWING_DIR.
    '^images/drawings/\d+\.png$',
    # Icones de la fenetre des commandes : ControlsHelpRules_IconPath (ui/input/<nom>.png),
    # noms listes dans ControlsHelpRules, verifies par tests	est_controls_help_rules.au3.
    '^images/ui/input/[a-z0-9_]+\.png$'
)

$AssetRoots = '(?:images|sounds|fonts)'
$AssetExtensions = '(?:png|jpg|wav|mp3|ttf)'

# Retire les commentaires AutoIt : blocs #cs / #ce (ou #comments-start /
# #comments-end), puis tout ce qui suit un ';' hors chaine sur chaque ligne.
function Remove-AutoItComments([string]$Source) {
    $Source = [regex]::Replace($Source, '(?ims)^\s*#c(?:s|omments-start)\b.*?^\s*#c(?:e|omments-end)\b[^\r\n]*', '')
    return [regex]::Replace($Source, '(?m)^((?:[^;"''\r\n]|"[^"\r\n]*"|''[^''\r\n]*'')*);[^\r\n]*', '$1')
}

# --- Texte examine ---------------------------------------------------------------
$builder = New-Object System.Text.StringBuilder
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $RepoRoot 'src') -Recurse -File -Filter '*.au3') {
    [void]$builder.AppendLine((Remove-AutoItComments ([System.IO.File]::ReadAllText($file.FullName, $Utf8))))
}
$LangDir = Join-Path $RepoRoot 'lang'
if (Test-Path $LangDir) {
    foreach ($file in Get-ChildItem -LiteralPath $LangDir -Recurse -File) {
        [void]$builder.AppendLine([System.IO.File]::ReadAllText($file.FullName, $Utf8))
    }
}
$Text = $builder.ToString().Replace('\', '/').ToLowerInvariant()

# --- Mentions : chemins relatifs, noms de fichiers, dossiers -------------------------
$RelPaths = New-Object 'System.Collections.Generic.HashSet[string]'
$FileNames = New-Object 'System.Collections.Generic.HashSet[string]'
$Dirs = New-Object 'System.Collections.Generic.HashSet[string]'

foreach ($match in [regex]::Matches($Text, "[\p{L}\p{N}_\-. /]*\.$AssetExtensions\b")) {
    $mention = $match.Value.Trim()
    $root = [regex]::Match($mention, "(?<![\p{L}\p{N}_])$AssetRoots/")
    if ($root.Success) {
        [void]$RelPaths.Add($mention.Substring($root.Index))
    }
    $name = $mention.Substring($mention.LastIndexOf('/') + 1)
    [void]$FileNames.Add($name)
    # Nom precede d'autres mots dans la meme chaine : le dernier mot seul.
    [void]$FileNames.Add($name.Substring($name.LastIndexOf(' ') + 1))
}
foreach ($match in [regex]::Matches($Text, "(?<![\p{L}\p{N}_])$AssetRoots(?:/[\p{L}\p{N}_\-. ]+)*")) {
    $dir = $match.Value.TrimEnd(' ', '.')
    while ($dir -ne '') {
        [void]$Dirs.Add($dir)
        $cut = $dir.LastIndexOf('/')
        if ($cut -lt 0) {
            break
        }
        $dir = $dir.Substring(0, $cut)
    }
}

# --- Fichiers non references ------------------------------------------------------------
$unused = New-Object System.Collections.ArrayList
foreach ($file in Get-ChildItem -LiteralPath $AssetsDir -Recurse -File) {
    if ($IgnoredFiles -contains $file.Name -or $IgnoredExtensions -contains $file.Extension.ToLowerInvariant()) {
        continue
    }
    $rel = $file.FullName.Substring($AssetsDir.Length + 1).Replace('\', '/')
    $relLower = $rel.ToLowerInvariant()
    $cut = $relLower.LastIndexOf('/')
    $dir = $(if ($cut -lt 0) { '' } else { $relLower.Substring(0, $cut) })
    $name = $relLower.Substring($cut + 1)

    if ($RelPaths.Contains($relLower)) {
        continue
    }
    if ($FileNames.Contains($name) -and $Dirs.Contains($dir)) {
        continue
    }
    $dynamic = $false
    foreach ($pattern in $DynamicPatterns) {
        if ($relLower -match $pattern) {
            $dynamic = $true
            break
        }
    }
    if ($dynamic) {
        continue
    }
    [void]$unused.Add([pscustomobject]@{ Path = $rel; Size = $file.Length })
}

if ($unused.Count -eq 0) {
    Write-Host 'check_assets : tous les fichiers de assets\ sont utilises.'
    exit 0
}

$totalKb = [math]::Round((($unused | Measure-Object -Property Size -Sum).Sum) / 1KB)
Write-Host "check_assets : $($unused.Count) fichier(s) de assets\ jamais reference(s) ($totalKb Ko) :"
foreach ($entry in ($unused | Sort-Object Path)) {
    Write-Host "  $($entry.Path)"
}
Write-Host 'Supprimer ces fichiers, ou, pour un chemin construit par le code, ajouter son motif a $DynamicPatterns.'
exit 1

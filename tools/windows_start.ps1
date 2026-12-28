# Startet das ausgelieferte Spiel auf Windows, prüft das Protokoll und macht Bilder vom Bildschirm.
# Aufruf: ./tools/windows_start.ps1 TrueSpeed-Windows.zip   Ergebnis liegt in start/
param([string]$Zip)
$ErrorActionPreference = "Stop"
Expand-Archive $Zip -DestinationPath game
New-Item -ItemType Directory -Force start | Out-Null
$exe = (Resolve-Path game/TrueSpeed.exe).Path
$out = (Resolve-Path start).Path
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

function Save-Screen([string]$name) {
	$b = [System.Windows.Forms.SystemInformation]::VirtualScreen
	$bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
	$g = [System.Drawing.Graphics]::FromImage($bmp)
	$g.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
	$bmp.Save("$out\$name.png")
	# Kleines Bild auch ins Protokoll, dort kommt man ohne Anmeldung heran.
	$small = New-Object System.Drawing.Bitmap $bmp, ([int]($b.Width * 0.6)), ([int]($b.Height * 0.6))
	$mem = New-Object System.IO.MemoryStream
	$small.Save($mem, [System.Drawing.Imaging.ImageFormat]::Jpeg)
	Write-Host "BILD $name $([Convert]::ToBase64String($mem.ToArray()))"
}

# Fehler des Spiels selbst. Dass der Rechner keine Grafikkarte und keinen Ton hat, zählt nicht.
function Test-Log([string]$name) {
	$text = Get-Content "$out\$name.log" -Raw
	Write-Host "--- $name"; Write-Host $text
	if ($text -match "SCRIPT ERROR|Parse Error|Failed to load|Can't open dynamic library|SHADER ERROR") { throw "${name}: Fehler im Protokoll" }
}

$p = Start-Process $exe -ArgumentList "--headless", "--fixed-fps", "60", "--quit-after", "1500", "--log-file", "$out\headless.log" -PassThru
$null = $p.Handle
if (-not $p.WaitForExit(240000)) { $p.Kill(); throw "Ohne Bild: hängt" }
Test-Log "headless"
if ($p.ExitCode -ne 0) { throw "Ohne Bild: Ende mit $($p.ExitCode)" }

$p = Start-Process $exe -ArgumentList "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle", "--windowed", "--resolution", "960x540", "--log-file", "$out\fenster.log" -PassThru
$null = $p.Handle
foreach ($t in 30, 90, 180) {
	Start-Sleep ($t - $last)
	$last = $t
	Save-Screen "fenster_$t"
	if ($p.HasExited) { Test-Log "fenster"; throw "Mit Fenster: nach $t s beendet mit $($p.ExitCode)" }
}
$p.Refresh()
Write-Host "Fenster: '$($p.MainWindowTitle)', antwortet: $($p.Responding), Speicher $([int]($p.WorkingSet64 / 1MB)) MB"
if ($p.MainWindowHandle -eq 0) { throw "Kein Fenster" }
$null = $p.CloseMainWindow()
if (-not $p.WaitForExit(60000)) { $p.Kill(); throw "Lässt sich nicht schließen" }
Test-Log "fenster"

# Selbst-Update: Das Spiel hält sich für uralt und muss die neueste veröffentlichte Fassung einbauen.
$user = "$env:APPDATA\Godot\app_userdata\$((Select-String -Path project.godot -Pattern '^config/name="(.*)"').Matches[0].Groups[1].Value)"
Remove-Item "$user\update.cfg" -ErrorAction SilentlyContinue
Set-Content "$user\engine.cfg" "[application]`n`nconfig/version=`"0.0.1`"`n"
$before = (Get-FileHash $exe).Hash
$p = Start-Process $exe -ArgumentList "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle", "--windowed", "--resolution", "960x540", "--log-file", "$out\update.log" -PassThru
$after = $before
for ($i = 0; $i -lt 30 -and $after -eq $before; $i++) {
	Start-Sleep 6
	if (Test-Path $exe) { try { $after = (Get-FileHash $exe).Hash } catch { } }
}
Start-Sleep 10
Save-Screen "update"
Get-Process TrueSpeed -ErrorAction SilentlyContinue | Stop-Process -Force
Test-Log "update"
if ($after -ne $before) { Write-Host "Selbst-Update: neue Fassung eingebaut" }
elseif (Test-Path "$user\update.cfg") { throw "Selbst-Update: gefunden, aber nicht eingebaut" }
else { Write-Host "Selbst-Update: NICHT GEPRÜFT, GitHub hat keine Antwort gegeben" }
Write-Host "Windows-Start in Ordnung"

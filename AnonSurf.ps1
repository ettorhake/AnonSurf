# AnonSurf Windows : Routage Systeme Complet + Kill-Switch Multi-Cartes + Rotation IP Europe
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $PSCommandPath) -Verb RunAs
    exit
}

$TorDir         = "C:\Tor"
$TorDataDir     = "$TorDir\Data"
$TorExePath     = "$TorDir\tor.exe"
$GeoIpPath      = "$TorDir\geoip"
$GeoIp6Path     = "$TorDir\geoip6"
$Tun2SocksPath  = "$TorDir\tun2socks-windows-amd64-v3.exe"
$WintunDllPath  = "$TorDir\wintun.dll"
$FirefoxExePath = "C:\Program Files\Mozilla Firefox\firefox.exe"
$TargetUrl      = "https://check.torproject.org"
$TorPort        = 9050
$TorControlPort = 9051
$TorDnsPort     = 53
$TunName        = "TorTun0"
$RulePrefix     = "Tor_Strict_Whitelist"

# Pays europeens rapides et fiables pour les noeuds de sortie Tor
$FastEuroExits  = "{nl},{de},{ch},{se},{fr},{be},{at},{no},{dk},{fi}"

$Global:PrimaryAdapterName = $null
$Global:SavedAdapters      = @()

function Test-ValidGeoIpFile {
    param([string]$FilePath)
    if (-not (Test-Path $FilePath)) { return $false }
    if ((Get-Item $FilePath).Length -lt 500000) { return $false }
    $FirstLine = Get-Content $FilePath -TotalCount 1 -ErrorAction SilentlyContinue
    if ($FirstLine -match "^<") { return $false }
    return $true
}

function Test-Prerequisites {
    Write-Host "[0/6] Exclusions Defender et verification des prerequis..." -ForegroundColor Yellow
    $Missing = $false
    if (-not (Test-Path $TorDir)) { New-Item -ItemType Directory -Path $TorDir -Force | Out-Null }
    if (-not (Test-Path $TorDataDir)) { New-Item -ItemType Directory -Path $TorDataDir -Force | Out-Null }

    try {
        $Mp = Get-MpPreference -ErrorAction SilentlyContinue
        if ($Mp) {
            if ($Mp.ExclusionPath -notcontains $TorDir) { Add-MpPreference -ExclusionPath $TorDir -ErrorAction SilentlyContinue }
            if ($Mp.ExclusionProcess -notcontains $Tun2SocksPath) { Add-MpPreference -ExclusionProcess $Tun2SocksPath -ErrorAction SilentlyContinue }
            if ($Mp.ExclusionProcess -notcontains $TorExePath) { Add-MpPreference -ExclusionProcess $TorExePath -ErrorAction SilentlyContinue }
        }
    } catch {}

    Get-ChildItem -Path $TorDir -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

    if (-not (Test-Path $TorExePath)) { Write-Host "[MANQUANT] tor.exe introuvable dans $TorDir" -ForegroundColor Red; $Missing = $true }
    if (-not (Test-Path $Tun2SocksPath)) { Write-Host "[MANQUANT] tun2socks-windows-amd64-v3.exe introuvable dans $TorDir" -ForegroundColor Red; $Missing = $true }
    if (-not (Test-Path $WintunDllPath)) { Write-Host "[MANQUANT] wintun.dll introuvable dans $TorDir" -ForegroundColor Red; $Missing = $true }

    # Verification obligatoire des bases GeoIP placees manuellement dans C:\Tor
    if (-not (Test-ValidGeoIpFile $GeoIpPath)) {
        Write-Host "[MANQUANT] geoip introuvable ou invalide dans $TorDir (placez le fichier geoip officiel dans $TorDir)" -ForegroundColor Red
        $Missing = $true
    }
    if (-not (Test-ValidGeoIpFile $GeoIp6Path)) {
        Write-Host "[MANQUANT] geoip6 introuvable ou invalide dans $TorDir (placez le fichier geoip6 officiel dans $TorDir)" -ForegroundColor Red
        $Missing = $true
    }

    if (-not (Test-Path $FirefoxExePath)) {
        $RegFF = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\firefox.exe" -ErrorAction SilentlyContinue).'(default)'
        if ($RegFF -and (Test-Path $RegFF)) { $script:FirefoxExePath = $RegFF }
        else { Write-Host "[MANQUANT] Firefox introuvable" -ForegroundColor Red; $Missing = $true }
    }

    $Port53 = Get-NetUDPEndpoint -LocalPort 53 -ErrorAction SilentlyContinue | Where-Object { $PSItem.LocalAddress -eq "127.0.0.1" -or $PSItem.LocalAddress -eq "0.0.0.0" }
    if ($Port53) {
        $PName = (Get-Process -Id $Port53.OwningProcess -ErrorAction SilentlyContinue).ProcessName
        Write-Host "[CONFLIT] Port UDP 53 occupe par '$PName' (PID: $($Port53.OwningProcess))." -ForegroundColor Red
        $Missing = $true
    }

    if ($Missing) { Pause; exit }
    Write-Host " -> Tous les prerequis (binaires + geoip + geoip6) sont valides !" -ForegroundColor Green
}

function Invoke-TorNewIdentity {
    Write-Host ""
    Write-Host "[Rotation IP] Demande d'un nouveau circuit Tor en Europe..." -ForegroundColor Cyan
    $CookieFile = "$TorDataDir\control_auth_cookie"
    if (-not (Test-Path $CookieFile)) {
        Write-Warning "Cookie de controle Tor introuvable."
        return
    }

    try {
        $CookieBytes = [System.IO.File]::ReadAllBytes($CookieFile)
        $CookieHex   = ($CookieBytes | ForEach-Object { $PSItem.ToString("x2") }) -join ""

        $TcpClient = New-Object System.Net.Sockets.TcpClient("127.0.0.1", $TorControlPort)
        $Stream    = $TcpClient.GetStream()
        $Writer    = New-Object System.IO.StreamWriter($Stream)
        $Reader    = New-Object System.IO.StreamReader($Stream)
        $Writer.AutoFlush = $true

        $Writer.WriteLine("AUTHENTICATE $CookieHex")
        $AuthResp = $Reader.ReadLine()
        if ($AuthResp -notmatch "^250") { throw "Echec authentification Tor ControlPort : $AuthResp" }

        $Writer.WriteLine("SIGNAL NEWNYM")
        $SignalResp = $Reader.ReadLine()
        $Writer.WriteLine("QUIT")
        $TcpClient.Close()

        if ($SignalResp -match "^250") {
            Write-Host " -> Nouveau circuit valide ! Recuperation de la nouvelle IP..." -ForegroundColor Green
            Start-Sleep -Seconds 2
            $IpJson = curl.exe -s --max-time 12 --socks5-hostname "127.0.0.1:$TorPort" "https://torproject.org"
            if ($IpJson) {
                $IpObj = $IpJson | ConvertFrom-Json
                Write-Host " -> Nouvelle IP de sortie Tor : $($IpObj.IP) (Tor actif : $($IpObj.IsTor))" -ForegroundColor Yellow
            } else {
                Write-Host " -> Circuit renouvele (verification IP en cours de stabilisation)." -ForegroundColor Yellow
            }
        } else {
            Write-Warning "Reponse inattendue de Tor : $SignalResp"
        }
    } catch {
        Write-Warning "Erreur lors de la rotation IP : $PSItem"
    }
}

function Clean-Session {
    Write-Host ""
    Write-Host "[Nettoyage] Restauration de toutes les cartes reseau et du pare-feu..." -ForegroundColor Cyan

    Set-NetFirewallProfile -Profile Domain,Private,Public -DefaultOutboundAction Allow -ErrorAction SilentlyContinue
    Get-NetFirewallRule -DisplayName "$RulePrefix*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
    Get-NetFirewallRule -DisplayName "Tor_System_KillSwitch*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue

    Stop-Process -Name "tun2socks-windows-amd64-v3" -Force -ErrorAction SilentlyContinue
    Stop-Process -Name "tor" -Force -ErrorAction SilentlyContinue

    foreach ($Saved in $Global:SavedAdapters) {
        Write-Host " -> Restauration de la carte : $($Saved.Name)" -ForegroundColor Gray
        if ($Saved.IPv6Enabled) {
            Enable-NetAdapterBinding -Name $Saved.Name -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue
        }
        Set-NetIPInterface -InterfaceIndex $Saved.ifIndex -AutomaticMetric Enabled -ErrorAction SilentlyContinue
        if ($Saved.OriginalDns -and $Saved.OriginalDns.Count -gt 0 -and $Saved.OriginalDns[0] -ne "127.0.0.1") {
            Set-DnsClientServerAddress -InterfaceIndex $Saved.ifIndex -ServerAddresses $Saved.OriginalDns -ErrorAction SilentlyContinue
        } else {
            netsh interface ip set dns name="$($Saved.Name)" dhcp 2>$null | Out-Null
        }
    }

    ipconfig /flushdns | Out-Null
    Write-Host " -> Toutes les cartes (Ethernet/Wi-Fi), IPv6, DNS et pare-feu ont ete restaures !" -ForegroundColor Green
}

$Win32Close = Add-Type -MemberDefinition '[DllImport("Kernel32")] public static extern bool SetConsoleCtrlHandler(HandlerRoutine Handler, bool Add); public delegate bool HandlerRoutine(int CtrlType);' -Name "Win32CloseStrictV20" -Namespace "KillSwitch" -PassThru
$CloseDel = [KillSwitch.Win32CloseStrictV20+HandlerRoutine]{ param($t) if ($t -in 0, 2, 6) { Clean-Session }; return $false }
[KillSwitch.Win32CloseStrictV20]::SetConsoleCtrlHandler($CloseDel, $true) | Out-Null

try {
    Test-Prerequisites

    Get-NetFirewallRule -DisplayName "$RulePrefix*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
    Get-NetFirewallRule -DisplayName "Tor_System_KillSwitch*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue

    Write-Host "[1/6] Detection de la carte principale (priorite Ethernet avec Internet) et sauvegarde des cartes..." -ForegroundColor Yellow

    $AllAdapters = Get-NetAdapter | Where-Object {
        $PSItem.Name -ne $TunName -and
        $PSItem.InterfaceDescription -notmatch "Wintun|Loopback|Pseudo" -and
        $PSItem.Status -ne "Disabled"
    }
    if (-not $AllAdapters) { throw "Aucune carte reseau active detectee." }

    $DefaultRoutes = Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Where-Object { $PSItem.NextHop -ne "10.10.10.1" -and $PSItem.NextHop -ne "0.0.0.0" }
    $InternetIfIndexes = $DefaultRoutes | Select-Object -ExpandProperty InterfaceIndex -Unique

    $InternetAdapters = $AllAdapters | Where-Object {
        $PSItem.Status -eq "Up" -and
        ($InternetIfIndexes -contains $PSItem.ifIndex) -and
        $PSItem.Name -notmatch "OpenVPN|VPS|Bluetooth|Virtual|VMware|Hyper-V"
    }

    $EthAdapter = $InternetAdapters | Where-Object { $PSItem.Name -match "Ethernet" -or $PSItem.InterfaceDescription -match "Ethernet|PCIe|Realtek|Intel" } | Select-Object -First 1
if ($EthAdapter) {
$PrimaryAdapter = $EthAdapter
} elseif ($InternetAdapters) {
$PrimaryAdapter = $InternetAdapters | Select-Object -First 1
} elseif ($DefaultRoutes) {
$BestRoute = $DefaultRoutes | Sort-Object { $PSItem.InterfaceMetric + $PSItem.RouteMetric } | Select-Object -First 1
$PrimaryAdapter = Get-NetAdapter -InterfaceIndex $BestRoute.InterfaceIndex
} else {
throw "Aucune connexion Internet active detectee."
}
$Global:PrimaryAdapterName = $PrimaryAdapter.Name
$PrimaryIp = (Get-NetIPAddress -InterfaceIndex $PrimaryAdapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
Write-Host " -> Carte principale selectionnee : $($PrimaryAdapter.Name) ($PrimaryIp)" -ForegroundColor Cyan
foreach ($Adapter in $AllAdapters) {
$IPv6Binding = Get-NetAdapterBinding -Name $Adapter.Name -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue
$OrigDns     = (Get-DnsClientServerAddress -InterfaceIndex $Adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses
$Global:SavedAdapters += [PSCustomObject]@{
Name        = $Adapter.Name
ifIndex     = $Adapter.ifIndex
IPv6Enabled = [bool]($IPv6Binding -and $IPv6Binding.Enabled)
OriginalDns = $OrigDns
}
Disable-NetAdapterBinding -Name $Adapter.Name -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue
Write-Host " -> IPv6 desactive et configuration sauvegardee : $($Adapter.Name)" -ForegroundColor Gray
}
Write-Host "[2/6] Demarrage de Tor (Noeuds Europe rapides + GeoIP + ControlPort $TorControlPort)..." -ForegroundColor Yellow
$GeneratedTorrc = "$TorDir\torrc_system"
$TorLog         = "$TorDir\tor.log"
if (Test-Path $TorLog) { Remove-Item $TorLog -Force }
$TorrcLines = @(
"DataDirectory $TorDataDir",
"SocksPort 127.0.0.1:$TorPort",
"ControlPort 127.0.0.1:$TorControlPort",
"CookieAuthentication 1",
"DNSPort 127.0.0.1:$TorDnsPort",
"GeoIPFile $GeoIpPath",
"GeoIPv6File $GeoIp6Path",
"ExitNodes $FastEuroExits",
"AutomapHostsOnResolve 1",
"VirtualAddrNetworkIPv4 10.192.0.0/10",
"Log notice file $TorLog"
)
Set-Content -Path $GeneratedTorrc -Value $TorrcLines -Encoding ASCII
Stop-Process -Name "tor" -Force -ErrorAction SilentlyContinue
Start-Process -FilePath $TorExePath -WorkingDirectory $TorDir -ArgumentList @("-f", $GeneratedTorrc) -WindowStyle Hidden
$timeout = 90; $elapsed = 0; $bootstrapped = $false; $lastPct = ""
while ($elapsed -lt $timeout) {
if (Test-Path $TorLog) {
$logContent = Get-Content $TorLog -Raw -ErrorAction SilentlyContinue
if ($logContent -match "Bootstrapped 100%") {
Write-Host " 100%!" -ForegroundColor Green
$bootstrapped = $true
break
}
$matchesPct = [regex]::Matches($logContent, "Bootstrapped (\d+%)")
if ($matchesPct.Count -gt 0) {
$curPct = $matchesPct[$matchesPct.Count - 1].Groups[1].Value
if ($curPct -ne $lastPct) {
Write-Host " $curPct" -NoNewline -ForegroundColor Cyan
$lastPct = $curPct
}
}
}
Start-Sleep -Seconds 1; $elapsed++; Write-Host "." -NoNewline
}
Write-Host ""
if (-not $bootstrapped) {
if (Test-Path $TorLog) {
Write-Host "--- Dernieres lignes de tor.log ---" -ForegroundColor Red
Get-Content $TorLog -Tail 15
}
throw "Tor n'a pas atteint 100% de connexion."
}
Write-Host " -> Circuit Tor Europe etabli a 100% !" -ForegroundColor Green
Write-Host "[3/6] Creation de l'interface virtuelle $TunName et verrouillage DNS..." -ForegroundColor Yellow
Stop-Process -Name "tun2socks-windows-amd64-v3" -Force -ErrorAction SilentlyContinue
$TunLog = "$TorDir\tun2socks.log"
if (Test-Path $TunLog) { Remove-Item $TunLog -Force }
Start-Process -FilePath $Tun2SocksPath -WorkingDirectory $TorDir -ArgumentList @("--device", "tun://$TunName", "--proxy", "socks5://127.0.0.1:$TorPort", "--interface", $Global:PrimaryAdapterName) -RedirectStandardError $TunLog -WindowStyle Hidden
$TunAdapter = $null
for ($i = 0; $i -lt 10; $i++) {
Start-Sleep -Seconds 1
$TunAdapter = Get-NetAdapter -Name $TunName -ErrorAction SilentlyContinue
if ($TunAdapter) { break }
}
if (-not $TunAdapter) { throw "L'interface virtuelle $TunName n'a pas pu etre creee." }
netsh interface ip set address name="$TunName" source=static address=10.10.10.2 mask=255.255.255.0 gateway=10.10.10.1 | Out-Null
Set-DnsClientServerAddress -InterfaceIndex $TunAdapter.ifIndex -ServerAddresses ("127.0.0.1")
foreach ($Saved in $Global:SavedAdapters) {
Set-DnsClientServerAddress -InterfaceIndex $Saved.ifIndex -ServerAddresses ("127.0.0.1") -ErrorAction SilentlyContinue
}
ipconfig /flushdns | Out-Null
Write-Host "[4/6] Verrouillage strict du Pare-feu (Whitelist Tor uniquement)..." -ForegroundColor Yellow
New-NetFirewallRule -DisplayName "$($RulePrefix)_Allow_Tor_Out" -Direction Outbound -Program $TorExePath -Protocol TCP -Action Allow -Profile Any | Out-Null
New-NetFirewallRule -DisplayName "$($RulePrefix)_Allow_Tun_TCP" -Direction Outbound -LocalAddress "10.10.10.2" -Protocol TCP -Action Allow -Profile Any | Out-Null
New-NetFirewallRule -DisplayName "$($RulePrefix)_Allow_Loopback" -Direction Outbound -RemoteAddress "127.0.0.0/8" -Action Allow -Profile Any | Out-Null
Set-NetFirewallProfile -Profile Domain,Private,Public -DefaultOutboundAction Block
Write-Host "[5/6] Bascule du trafic Windows dans Tor (toutes cartes physiques en metrique 500)..." -ForegroundColor Yellow
Set-NetIPInterface -InterfaceIndex $TunAdapter.ifIndex -InterfaceMetric 1 -ErrorAction SilentlyContinue
foreach ($Saved in $Global:SavedAdapters) {
Set-NetIPInterface -InterfaceIndex $Saved.ifIndex -InterfaceMetric 500 -ErrorAction SilentlyContinue
}
Write-Host "[6/6] TOUT VOTRE PC EST 100% VERROUILLE SOUS TOR (ETHERNET + WI-FI SECURISES) !" -ForegroundColor Green
Start-Process -FilePath $FirefoxExePath -ArgumentList @($TargetUrl)
Write-Host ""
Write-Host "==========================================================================" -ForegroundColor Cyan
Write-Host " COMMANDES EN DIRECT :" -ForegroundColor White
Write-Host "  [R] -> Changer d'IP maintenant (Rotation relais Europe rapide)" -ForegroundColor Yellow
Write-Host "  [Q] -> Quitter Tor et restaurer toutes vos cartes reseau" -ForegroundColor Red
Write-Host "==========================================================================" -ForegroundColor Cyan
while ($true) {
if ([Console]::KeyAvailable) {
$Key = [Console]::ReadKey($true)
if ($Key.Key -eq 'R') {
Invoke-TorNewIdentity
} elseif ($Key.Key -eq 'Q') {
break
}
}
Start-Sleep -Milliseconds 150
}
} catch {
Write-Error $PSItem
Pause
} finally {
Clean-Session
Start-Sleep -Seconds 2
}
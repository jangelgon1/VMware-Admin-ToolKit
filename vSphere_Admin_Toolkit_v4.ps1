<#
.SYNOPSIS
    VMware vSphere Admin Toolkit (PowerCLI) - v4
.DESCRIPTION
    Herramienta unificada con menú interactivo y ejecución CLI para:
      1. Daily Morning Health Check (HTML + Multipathing + NTP + Backups + Correo)
      2. Pre-Maintenance Validation (Backup ESXi .tgz + vDS .zip + RDM/PCI + ZIP)
      3. Post-Incident Troubleshooting (HTML + CPU Ready/Latencia + Logs vm-support)
      4. Security & Compliance Audit (HTML + vDS + Certificados SSL + ZIP)
      5. Security Auto-Remediation (Dry-Run por defecto + Exclusiones de red)
    Carga automáticamente 'config.psd1' si existe junto al script, manteniendo
    prioridad para los parámetros explícitos pasados por línea de comandos.
.EXAMPLE
    .\vSphere_Admin_Toolkit_v4.ps1
.EXAMPLE
    .\vSphere_Admin_Toolkit_v4.ps1 -Modo Daily -EnviarCorreo
.EXAMPLE
    .\vSphere_Admin_Toolkit_v4.ps1 -Modo Audit -vCenter "vc02.tudominio.local" -ConfigPath "C:\Scripts\vc02.psd1"
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $false)]
    [ValidateSet("Menu", "Daily", "PreMaintenance", "Incident", "Audit", "Remediate")]
    [string]$Modo = "Menu",

    [Parameter(Mandatory = $false)]
    [string]$vCenter = "vcenter.tudominio.local",

    [Parameter(Mandatory = $false)]
    [string]$CarpetaSalidaBase = "C:\Temp\vSphere_Toolkit",

    [Parameter(Mandatory = $false)]
    [string]$ConfigPath = (Join-Path $PSScriptRoot "config.psd1"),

    [Parameter(Mandatory = $false)]
    [switch]$EnviarCorreo,

    [Parameter(Mandatory = $false)]
    [switch]$DescargarLogs,

    [Parameter(Mandatory = $false)]
    [switch]$AplicarCambios
)

# ==============================================================================
# VALORES POR DEFECTO Y CARGA DE CONFIGURACIÓN EXTERNA (config.psd1)
# ==============================================================================
$Config = @{
    vCenter             = $vCenter
    CarpetaSalidaBase   = $CarpetaSalidaBase
    MinDatastoreFreePct = 15
    MaxSnapshotDays     = 3
    MaxBackupDays       = 2
    ExcluirVMsBackup    = "vCLS*|Veeam*|Proxy*"
    HorasIncidente      = 24
    UmbralCPUHost       = 85
    UmbralRAMHost       = 85
    UmbralCpuReadyPct   = 5.0
    UmbralLatenciaMs    = 20
    DiasAlertaCert      = 60
    NtpServers          = @("0.es.pool.ntp.org", "1.es.pool.ntp.org")
    SyslogTarget        = "udp://syslog.tudominio.local:514"
    ExcluirRedesRegex   = "IDS|IPS|Promiscuous|SPAN"
    EnviarCorreo        = [bool]$EnviarCorreo
    SmtpServer          = "smtp.tudominio.local"
    SmtpPort            = 25
    MailFrom            = "vmware-toolkit@tudominio.local"
    MailTo              = @("admin-sistemas@tudominio.local")
}

$ConfigCargadoDesde = "Valores internos por defecto"
if (Test-Path -Path $ConfigPath) {
    try {
        $ExternalConfig = Import-PowerShellDataFile -Path $ConfigPath -ErrorAction Stop
        foreach ($key in $ExternalConfig.Keys) {
            if ($Config.ContainsKey($key)) {
                $Config[$key] = $ExternalConfig[$key]
            }
        }
        $ConfigCargadoDesde = $ConfigPath
    } catch {
        Write-Warning "No se pudo leer '$ConfigPath': $_. Se usarán los valores por defecto."
    }
}

# Los parámetros explícitos de línea de comandos prevalecen sobre config.psd1
if ($PSBoundParameters.ContainsKey('vCenter'))           { $Config.vCenter = $vCenter }
if ($PSBoundParameters.ContainsKey('CarpetaSalidaBase')) { $Config.CarpetaSalidaBase = $CarpetaSalidaBase }
if ($PSBoundParameters.ContainsKey('EnviarCorreo'))      { $Config.EnviarCorreo = [bool]$EnviarCorreo }

# Asignar variables globales de trabajo
$vCenter             = $Config.vCenter
$CarpetaSalidaBase   = $Config.CarpetaSalidaBase
$MinDatastoreFreePct = $Config.MinDatastoreFreePct
$MaxSnapshotDays     = $Config.MaxSnapshotDays
$MaxBackupDays       = $Config.MaxBackupDays
$ExcluirVMsBackup    = $Config.ExcluirVMsBackup
$HorasIncidente      = $Config.HorasIncidente
$UmbralCPUHost       = $Config.UmbralCPUHost
$UmbralRAMHost       = $Config.UmbralRAMHost
$UmbralCpuReadyPct   = $Config.UmbralCpuReadyPct
$UmbralLatenciaMs    = $Config.UmbralLatenciaMs
$DiasAlertaCert      = $Config.DiasAlertaCert
$NtpServers          = $Config.NtpServers
$SyslogTarget        = $Config.SyslogTarget
$ExcluirRedesRegex   = $Config.ExcluirRedesRegex
$ActivarEnvioCorreo  = $Config.EnviarCorreo
$SmtpServer          = $Config.SmtpServer
$SmtpPort            = $Config.SmtpPort
$MailFrom            = $Config.MailFrom
$MailTo              = $Config.MailTo

# ==============================================================================
# FUNCIONES COMPARTIDAS (HTML Y CORREO)
# ==============================================================================
function Get-ReportCSS {
    param ([string]$PrimaryColor = "#005073", [string]$AccentColor = "#107dac")
    return @"
<style>
    body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f4f6f9; color: #333; margin: 20px; }
    h1 { color: $PrimaryColor; border-bottom: 3px solid $PrimaryColor; padding-bottom: 8px; }
    h2 { color: $AccentColor; margin-top: 25px; font-size: 16px; border-left: 4px solid $AccentColor; padding-left: 10px; }
    .timestamp { color: #666; font-size: 13px; margin-bottom: 20px; }
    table { border-collapse: collapse; width: 100%; background-color: #fff; box-shadow: 0 1px 3px rgba(0,0,0,0.1); margin-bottom: 15px; font-size: 13px; }
    th { background-color: $PrimaryColor; color: #ffffff; text-align: left; padding: 10px; }
    td { border-bottom: 1px solid #e0e0e0; padding: 8px 10px; }
    tr:nth-child(even) { background-color: #f8f9fa; }
    .ok-box { background-color: #e6f4ea; color: #137333; border-left: 4px solid #137333; padding: 10px 14px; font-weight: 500; border-radius: 3px; font-size: 13px; }
    .info-box { background-color: #e8f0fe; color: #1967d2; border-left: 4px solid #1967d2; padding: 10px 14px; font-weight: 500; border-radius: 3px; font-size: 13px; }
    .footer { margin-top: 30px; font-size: 11px; color: #888; text-align: center; }
</style>
"@
}

function Format-SectionHTML {
    param ([string]$Title, $Data, [string]$OkMessage)
    $section = "<h2>$Title</h2>"
    if ($Data) {
        $section += ($Data | ConvertTo-Html -Fragment)
    } else {
        $section += "<div class='ok-box'>&#10004; $OkMessage</div>"
    }
    return $section
}

function Send-ToolkitMail {
    param ([string]$Subject, [string]$HtmlBody, [string]$AttachmentPath = $null)
    if (-not $ActivarEnvioCorreo) { return }
    try {
        $mailParams = @{
            From        = $MailFrom
            To          = $MailTo
            Subject     = $Subject
            Body        = $HtmlBody
            BodyAsHtml  = $true
            SmtpServer  = $SmtpServer
            Port        = $SmtpPort
            Encoding    = "UTF8"
            ErrorAction = "Stop"
        }
        if ($AttachmentPath -and (Test-Path $AttachmentPath)) {
            $mailParams["Attachments"] = $AttachmentPath
        }
        Send-MailMessage @mailParams
        Write-Host " -> Correo enviado correctamente a $($MailTo -join ', ')" -ForegroundColor Green
    } catch {
        Write-Warning "No se pudo enviar el correo: $_"
    }
}

# ==============================================================================
# MÓDULO 1: DAILY MORNING HEALTH CHECK
# ==============================================================================
function Invoke-DailyHealthCheck {
    param ([bool]$AbrirNavegador = $true)
    $FechaTag    = Get-Date -Format 'yyyyMMdd_HHmm'
    $FechaActual = Get-Date -Format 'dd/MM/yyyy HH:mm'
    New-Item -ItemType Directory -Path $CarpetaSalidaBase -Force | Out-Null
    $RutaHTML    = Join-Path $CarpetaSalidaBase "01_Daily_HealthCheck_$FechaTag.html"

    Write-Host "`nIniciando Daily Morning Health Check..." -ForegroundColor Cyan
    $CuerpoHTML = @()
    $CuerpoHTML += "<h1>Informe Diario de Salud - VMware vSphere</h1>"
    $CuerpoHTML += "<div class='timestamp'><strong>vCenter:</strong> $vCenter &nbsp;|&nbsp; <strong>Generado:</strong> $FechaActual</div>"

    # 1. Alarmas
    Write-Host " [1/9] Alarmas activas..." -ForegroundColor Gray
    $root = Get-Folder -NoRecursion
    $alarms = $root.ExtensionData.TriggeredAlarmState | Where-Object { $_.OverallStatus -ne "green" } |
        Select-Object @{N="Objeto";E={(Get-View $_.Entity).Name}}, @{N="Alarma";E={(Get-View $_.Alarm).Info.Name}},
                      @{N="Severidad";E={$_.OverallStatus.ToString().ToUpper()}}, @{N="Fecha";E={$_.Time}}
    $CuerpoHTML += Format-SectionHTML -Title "1. Alarmas Activas en vCenter" -Data $alarms -OkMessage "Sin alarmas activas en vCenter."

    # 2. Hosts ESXi
    Write-Host " [2/9] Estado de hosts ESXi..." -ForegroundColor Gray
    $badHosts = Get-VMHost | Where-Object { $_.ConnectionState -ne "Connected" -or $_.PowerState -ne "PoweredOn" } |
        Select-Object @{N="Host";E={$_.Name}}, @{N="Conexión";E={$_.ConnectionState}}, @{N="Energía";E={$_.PowerState}}, Version
    $CuerpoHTML += Format-SectionHTML -Title "2. Hosts ESXi con Problemas o en Mantenimiento" -Data $badHosts -OkMessage "Todos los hosts ESXi están conectados y operativos."

    # 3. Sensores Hardware
    Write-Host " [3/9] Sensores de hardware..." -ForegroundColor Gray
    $hwAlerts = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        $hs = Get-View -Id $esx.ExtensionData.ConfigManager.HealthStatusSystem
        $hs.Runtime.SystemHealthInfo.NumericSensorInfo | Where-Object { $_.HealthState.Label -ne 'Green' -and $_.Name -notmatch 'Rollup' } |
            Select-Object @{N='Host';E={$esx.Name}}, @{N='Sensor';E={$_.Name}}, @{N='Estado';E={$_.HealthState.Label}}
    }
    $CuerpoHTML += Format-SectionHTML -Title "3. Alertas de Hardware Físico" -Data $hwAlerts -OkMessage "Sensores de hardware sin fallos."

    # 4. Datastores
    Write-Host " [4/9] Espacio en datastores..." -ForegroundColor Gray
    $badDS = Get-Datastore | Where-Object { $_.State -ne "Available" -or $_.Accessible -eq $false -or (($_.FreeSpaceGB / $_.CapacityGB) * 100) -lt $MinDatastoreFreePct } |
        Select-Object @{N="Datastore";E={$_.Name}}, State, Accessible, @{N="Capacidad_GB";E={[math]::Round($_.CapacityGB,1)}},
                      @{N="Libre_GB";E={[math]::Round($_.FreeSpaceGB,1)}}, @{N="Libre_%";E={[math]::Round(($_.FreeSpaceGB / $_.CapacityGB) * 100, 1)}} | Sort-Object "Libre_%"
    $CuerpoHTML += Format-SectionHTML -Title "4. Datastores (< $MinDatastoreFreePct% libre o desconectados)" -Data $badDS -OkMessage "Todos los datastores tienen espacio suficiente y están accesibles."

    # 5. Multipathing
    Write-Host " [5/9] Rutas de almacenamiento..." -ForegroundColor Gray
    $badPaths = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        Get-ScsiLun -VmHost $esx -LunType disk | Get-ScsiLunPath | Where-Object { $_.State -ne "Active" -and $_.State -ne "Standby" } |
            Select-Object @{N="Host";E={$esx.Name}}, @{N="Ruta_LUN";E={$_.Name}}, @{N="Estado";E={$_.State}}
    }
    $CuerpoHTML += Format-SectionHTML -Title "5. Rutas de Almacenamiento Degradadas o Caídas" -Data $badPaths -OkMessage "Todas las rutas de almacenamiento (LUNs) están activas."

    # 6. NTP
    Write-Host " [6/9] Sincronización NTP..." -ForegroundColor Gray
    $ntpIssues = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        $ntpService = Get-VMHostService -VMHost $esx | Where-Object { $_.Key -eq "ntpd" }
        $ntpServers = Get-VMHostNtpServer -VMHost $esx
        if ($ntpService.Running -eq $false -or $ntpService.Policy -ne "on" -or -not $ntpServers) {
            [PSCustomObject]@{ Host = $esx.Name; Servicio_Activo = $ntpService.Running; Política_Inicio = $ntpService.Policy; Servidores_NTP = ($ntpServers -join ", ") }
        }
    }
    $CuerpoHTML += Format-SectionHTML -Title "6. Hosts con Problemas de Sincronización NTP" -Data $ntpIssues -OkMessage "Servicio NTP activo y sincronizando en todos los hosts."

    # 7. Snapshots
    Write-Host " [7/9] Snapshots antiguos..." -ForegroundColor Gray
    $oldSnaps = Get-VM | Get-Snapshot | Where-Object { $_.Created -lt (Get-Date).AddDays(-$MaxSnapshotDays) } |
        Select-Object @{N="Máquina Virtual";E={$_.VM.Name}}, @{N="Snapshot";E={$_.Name}}, @{N="Creado";E={$_.Created}}, @{N="Tamaño_GB";E={[math]::Round($_.SizeGB,2)}}
    $CuerpoHTML += Format-SectionHTML -Title "7. Snapshots con más de $MaxSnapshotDays días" -Data $oldSnaps -OkMessage "No hay snapshots antiguos."

    # 8. Backups en Notas/Atributos
    Write-Host " [8/9] Estado de backups en VMs..." -ForegroundColor Gray
    $backupAlerts = foreach ($vm in (Get-VM | Where-Object { $_.Name -notmatch $ExcluirVMsBackup })) {
        $textoBackup = "$($vm.Notes) $($vm.CustomFields.Values -join ' ')"
        if ($textoBackup -match "(\d{1,2}[/-]\d{1,2}[/-]\d{2,4}|\d{4}[/-]\d{1,2}[/-]\d{1,2})") {
            try {
                $fechaBackup = [datetime]::Parse($Matches[0])
                if ($fechaBackup -lt (Get-Date).AddDays(-$MaxBackupDays)) {
                    [PSCustomObject]@{ Máquina_Virtual = $vm.Name; Estado_VM = $vm.PowerState; Último_Backup = $fechaBackup.ToString("dd/MM/yyyy"); Motivo = "Copia desactualizada (> $MaxBackupDays días)" }
                }
            } catch {}
        } else {
            [PSCustomObject]@{ Máquina_Virtual = $vm.Name; Estado_VM = $vm.PowerState; Último_Backup = "Sin registro"; Motivo = "Sin etiqueta de backup en Notas/Atributos" }
        }
    }
    $CuerpoHTML += Format-SectionHTML -Title "8. VMs sin Backup Reciente (> $MaxBackupDays días o sin registro)" -Data $backupAlerts -OkMessage "Todas las VMs monitorizadas cuentan con copia de seguridad reciente."

    # 9. Clusters HA/DRS
    Write-Host " [9/9] Estado de HA y DRS..." -ForegroundColor Gray
    $badClusters = Get-Cluster | Where-Object { $_.HAEnabled -eq $false -or $_.DrsEnabled -eq $false } |
        Select-Object @{N="Cluster";E={$_.Name}}, HAEnabled, DrsEnabled, DrsAutomationLevel
    $CuerpoHTML += Format-SectionHTML -Title "9. Clusters con HA o DRS Desactivado" -Data $badClusters -OkMessage "HA y DRS habilitados en todos los clusters."

    $CuerpoHTML += "<div class='footer'>Generado automáticamente mediante vSphere Admin Toolkit v4</div>"
    $HTMLCompleto = ConvertTo-Html -Head (Get-ReportCSS) -Body ($CuerpoHTML -join "`n") -Title "vSphere Daily Health Check" | Out-String
    $HTMLCompleto | Out-File -FilePath $RutaHTML -Encoding UTF8

    Write-Host "`nOK: Informe diario guardado en: $RutaHTML" -ForegroundColor Green
    Send-ToolkitMail -Subject "[vSphere Health Check] Informe Diario - $(Get-Date -Format 'dd/MM/yyyy')" -HtmlBody $HTMLCompleto
    if ($AbrirNavegador) { Start-Process $RutaHTML }
}

# ==============================================================================
# MÓDULO 2: PRE-MAINTENANCE / UPGRADE VALIDATION
# ==============================================================================
function Invoke-PreMaintenanceCheck {
    $FechaTag      = Get-Date -Format 'yyyyMMdd_HHmm'
    $CarpetaRun    = Join-Path $CarpetaSalidaBase "02_PreMaintenance_$FechaTag"
    $CarpetaBackup = Join-Path $CarpetaRun "Backup_Configs"
    $CarpetaCSV    = Join-Path $CarpetaRun "CSV_Evidencias"
    New-Item -ItemType Directory -Path $CarpetaBackup, $CarpetaCSV -Force | Out-Null

    $ArchivoLogTXT = Join-Path $CarpetaRun "Validacion_PreMantenimiento_$FechaTag.txt"
    Start-Transcript -Path $ArchivoLogTXT -Append | Out-Null

    Write-Host "`n=======================================================" -ForegroundColor Yellow
    Write-Host "   VALIDACIÓN PRE-MANTENIMIENTO ($(Get-Date -Format 'dd/MM/yyyy HH:mm'))" -ForegroundColor Yellow
    Write-Host "=======================================================" -ForegroundColor Yellow

    Write-Host "`n[1/9] INVENTARIO DE VERSIONES Y ESTADO DE HOSTS" -ForegroundColor Cyan
    $hostsData = Get-VMHost | Select-Object Name, ConnectionState, PowerState, Version, Build,
        @{N="Uptime_Dias";E={[math]::Round(((Get-Date) - $_.ExtensionData.Runtime.BootTime).TotalDays, 1)}} | Sort-Object Name
    $hostsData | Format-Table -AutoSize
    $hostsData | Export-Csv -Path (Join-Path $CarpetaCSV "01_Hosts_Baseline.csv") -NoTypeInformation -Encoding UTF8

    Write-Host "`n[2/9] RESPALDO DE HOSTS ESXI, RED VMKERNEL Y vDS" -ForegroundColor Cyan
    foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        Get-VMHostFirmware -VMHost $esx -BackupConfiguration -DestinationPath $CarpetaBackup | Out-Null
        Write-Host " -> Backup firmware ESXi: $($esx.Name)" -ForegroundColor Gray
    }
    foreach ($vds in (Get-VDSwitch -ErrorAction SilentlyContinue)) {
        $vdsFile = Join-Path $CarpetaBackup "vDS_Backup_$($vds.Name)_$FechaTag.zip"
        Export-VDSwitch -VDSwitch $vds -Description "Backup Pre-Mantenimiento $FechaTag" -Destination $vdsFile | Out-Null
        Write-Host " -> Backup vDS: $($vds.Name)" -ForegroundColor Gray
    }
    $netConfig = Get-VMHost | Get-VMHostNetworkAdapter | Select-Object VMHost, Name, IP, SubnetMask, Mac, PortGroupName, vMotionEnabled, ManagementTrafficEnabled
    $netConfig | Export-Csv -Path (Join-Path $CarpetaCSV "02_Backup_Red_VMkernel.csv") -NoTypeInformation -Encoding UTF8

    Write-Host "`n[3/9] VMs CON CD/DVD CONECTADO" -ForegroundColor Cyan
    $isos = Get-VM | Get-CDDrive | Where-Object { $_.ConnectionState.Connected -eq $true } | Select-Object @{N="VM";E={$_.Parent.Name}}, IsoPath, @{N="Host";E={$_.Parent.VMHost.Name}}
    if ($isos) { $isos | Format-Table -AutoSize; $isos | Export-Csv -Path (Join-Path $CarpetaCSV "03_Bloqueos_ISOs.csv") -NoTypeInformation -Encoding UTF8 }
    else { Write-Host "OK: Ninguna VM tiene unidades CD/DVD conectadas." -ForegroundColor Green }

    Write-Host "`n[4/9] VMs EN ALMACENAMIENTO LOCAL" -ForegroundColor Cyan
    $localVMs = foreach ($ds in (Get-Datastore | Where-Object { $_.ExtensionData.Summary.MultipleHostAccess -eq $false })) {
        Get-VM -Datastore $ds | Select-Object Name, PowerState, @{N="Datastore_Local";E={$ds.Name}}, @{N="Host";E={$_.VMHost.Name}}
    }
    if ($localVMs) { $localVMs | Format-Table -AutoSize; $localVMs | Export-Csv -Path (Join-Path $CarpetaCSV "04_Bloqueos_Discos_Locales.csv") -NoTypeInformation -Encoding UTF8 }
    else { Write-Host "OK: No hay VMs alojadas en discos locales." -ForegroundColor Green }

    Write-Host "`n[5/9] VMs CON PASSTHROUGH PCI, USB O DISCOS RDM" -ForegroundColor Cyan
    $hwPass = foreach ($vm in Get-VM) {
        foreach ($r in ($vm | Get-HardDisk | Where-Object { $_.DiskType -match "Raw" })) {
            [PSCustomObject]@{ VM = $vm.Name; Host = $vm.VMHost.Name; Tipo = "Disco RDM ($($r.DiskType))"; Detalle = $r.ScsiCanonicalName }
        }
        foreach ($dev in $vm.ExtensionData.Config.Hardware.Device) {
            if ($dev -is [VMware.Vim.VirtualPCIPassthrough]) { [PSCustomObject]@{ VM = $vm.Name; Host = $vm.VMHost.Name; Tipo = "PCI Passthrough"; Detalle = $dev.DeviceInfo.Label } }
            elseif ($dev -is [VMware.Vim.VirtualUSB]) { [PSCustomObject]@{ VM = $vm.Name; Host = $vm.VMHost.Name; Tipo = "Dispositivo USB"; Detalle = $dev.DeviceInfo.Label } }
        }
    }
    if ($hwPass) { $hwPass | Format-Table -AutoSize; $hwPass | Export-Csv -Path (Join-Path $CarpetaCSV "05_Bloqueos_Passthrough_RDM.csv") -NoTypeInformation -Encoding UTF8 }
    else { Write-Host "OK: Sin dispositivos PCI Passthrough, USB ni discos RDM." -ForegroundColor Green }

    Write-Host "`n[6/9] REGLAS DE AFINIDAD DRS" -ForegroundColor Cyan
    $drsRules = Get-Cluster | Get-DrsRule | Select-Object @{N="Cluster";E={$_.Cluster.Name}}, Name, Enabled, KeepTogether, Type
    $vmHostRules = Get-Cluster | Get-DrsVMHostRule | Select-Object @{N="Cluster";E={$_.Cluster.Name}}, Name, Enabled, Type, VMGroup, VMHostGroup
    if ($drsRules -or $vmHostRules) {
        if ($drsRules) { $drsRules | Format-Table -AutoSize; $drsRules | Export-Csv -Path (Join-Path $CarpetaCSV "06a_Reglas_DRS_VM.csv") -NoTypeInformation -Encoding UTF8 }
        if ($vmHostRules) { $vmHostRules | Format-Table -AutoSize; $vmHostRules | Export-Csv -Path (Join-Path $CarpetaCSV "06b_Reglas_DRS_Host.csv") -NoTypeInformation -Encoding UTF8 }
    } else { Write-Host "OK: No hay reglas DRS restrictivas." -ForegroundColor Green }

    Write-Host "`n[7/9] RUTAS DE ALMACENAMIENTO" -ForegroundColor Cyan
    $badPaths = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        Get-ScsiLun -VmHost $esx -LunType disk | Get-ScsiLunPath | Where-Object { $_.State -ne "Active" -and $_.State -ne "Standby" } |
            Select-Object @{N="Host";E={$esx.Name}}, Name, State
    }
    if ($badPaths) { $badPaths | Format-Table -AutoSize; $badPaths | Export-Csv -Path (Join-Path $CarpetaCSV "07_Rutas_Storage_Caidas.csv") -NoTypeInformation -Encoding UTF8 }
    else { Write-Host "OK: Todas las rutas de almacenamiento están operativas." -ForegroundColor Green }

    Write-Host "`n[8/9] INTERFACES DE RED FÍSICAS" -ForegroundColor Cyan
    $downNics = Get-VMHost | Get-VMHostNetworkAdapter -Physical | Where-Object { $_.BitRatePerSec -eq 0 -or $null -eq $_.BitRatePerSec } | Select-Object VMHost, Name, Mac, BitRatePerSec
    if ($downNics) { $downNics | Format-Table -AutoSize; $downNics | Export-Csv -Path (Join-Path $CarpetaCSV "08_NICs_Fisicas_Caidas.csv") -NoTypeInformation -Encoding UTF8 }
    else { Write-Host "OK: Todas las tarjetas de red físicas tienen enlace activo." -ForegroundColor Green }

    Write-Host "`n[9/9] USO DE RECURSOS POR CLUSTER (N-1)" -ForegroundColor Cyan
    $capData = foreach ($cl in Get-Cluster) {
        $hosts = $cl | Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" }
        $cpuTotal = ($hosts | Measure-Object CpuTotalMhz -Sum).Sum
        $memTotal = ($hosts | Measure-Object MemoryTotalGB -Sum).Sum
        [PSCustomObject]@{
            Cluster = $cl.Name; Hosts_Activos = $hosts.Count
            CPU_Uso_Pct = if ($cpuTotal -gt 0) { [math]::Round((($hosts | Measure-Object CpuUsageMhz -Sum).Sum / $cpuTotal) * 100, 1) } else { 0 }
            RAM_Uso_Pct = if ($memTotal -gt 0) { [math]::Round((($hosts | Measure-Object MemoryUsageGB -Sum).Sum / $memTotal) * 100, 1) } else { 0 }
        }
    }
    $capData | Format-Table -AutoSize
    $capData | Export-Csv -Path (Join-Path $CarpetaCSV "09_Capacidad_Clusters.csv") -NoTypeInformation -Encoding UTF8

    $GuiaRollback = @"
================================================================================
GUÍA RÁPIDA DE RESTAURACIÓN (ROLLBACK) - GENERADA EL $(Get-Date -Format 'dd/MM/yyyy HH:mm')
================================================================================
1. RESTAURAR CONFIGURACIÓN DE UN HOST ESXI (.tgz):
   Set-VMHost -VMHost "esxi-host.tudominio.local" -State Maintenance
   Set-VMHostFirmware -VMHost "esxi-host.tudominio.local" -Restore -SourcePath "C:\Ruta\configBundle-esxi-host.tgz" -HostUser "root" -HostPassword "PasswordRoot"

2. RESTAURAR UN DISTRIBUTED VIRTUAL SWITCH (vDS) (.zip):
   Set-VDSwitch -VDSwitch "Nombre_vDS" -BackupPath "C:\Ruta\vDS_Backup_Nombre_vDS.zip"
================================================================================
"@
    $GuiaRollback | Out-File -FilePath (Join-Path $CarpetaBackup "README_Como_Restaurar.txt") -Encoding UTF8

    Stop-Transcript | Out-Null
    $ArchivoZIP = "$CarpetaRun.zip"
    Compress-Archive -Path "$CarpetaRun\*" -DestinationPath $ArchivoZIP -Force
    Write-Host "`nOK: Paquete pre-mantenimiento generado en: $ArchivoZIP" -ForegroundColor Green
}

# ==============================================================================
# MÓDULO 3: POST-INCIDENT TROUBLESHOOTING
# ==============================================================================
function Invoke-IncidentTroubleshooting {
    param ([bool]$AbrirNavegador = $true, [bool]$ForzarLogs = $false)

    $RecolectarLogs = $ForzarLogs
    if ($AbrirNavegador -and -not $ForzarLogs) {
        $respLogs = Read-Host "¿Deseas descargar los paquetes de logs (vm-support) de los hosts reiniciados? (S/N)"
        $RecolectarLogs = ($respLogs -match "^[sS]")
    }

    $FechaTag    = Get-Date -Format 'yyyyMMdd_HHmm'
    $FechaActual = Get-Date -Format 'dd/MM/yyyy HH:mm'
    $FechaInicio = (Get-Date).AddHours(-$HorasIncidente)
    $CarpetaRun  = Join-Path $CarpetaSalidaBase "03_IncidentReport_$FechaTag"
    $CarpetaLogs = Join-Path $CarpetaRun "Support_Bundles"
    New-Item -ItemType Directory -Path $CarpetaRun -Force | Out-Null
    $RutaHTML    = Join-Path $CarpetaRun "vSphere_Incident_Report_$FechaTag.html"

    Write-Host "`nEjecutando diagnóstico post-incidente (últimas $HorasIncidente horas)..." -ForegroundColor Cyan
    $CuerpoHTML = @()
    $CuerpoHTML += "<h1>Diagnóstico Post-Incidente - VMware vSphere</h1>"
    $CuerpoHTML += "<div class='timestamp'><strong>vCenter:</strong> $vCenter &nbsp;|&nbsp; <strong>Ventana:</strong> Últimas $HorasIncidente horas &nbsp;|&nbsp; <strong>Generado:</strong> $FechaActual</div>"

    Write-Host " [1/7] Reinicios de hosts..." -ForegroundColor Gray
    $hostsReiniciados = Get-VMHost | Where-Object { $_.ExtensionData.Runtime.BootTime -gt $FechaInicio }
    $rebootsTabla = $hostsReiniciados | Select-Object @{N="Host";E={$_.Name}}, @{N="Estado_Conexión";E={$_.ConnectionState}}, @{N="Hora_Arranque";E={$_.ExtensionData.Runtime.BootTime}}
    $CuerpoHTML += Format-SectionHTML -Title "1. Hosts ESXi Reiniciados (Últimas $HorasIncidente h)" -Data $rebootsTabla -OkMessage "Ningún host ESXi se ha reiniciado recientemente."

    Write-Host " [2/7] Eventos críticos y acciones de HA..." -ForegroundColor Gray
    $events = Get-VIEvent -Start $FechaInicio -MaxSamples 5000 | Where-Object {
        $_ -is [VMware.Vim.EventEx] -and ($_.Severity -eq "error" -or $_.EventTypeId -match "Das|HA|Failover|Lost|Disconnected|APD|PDL")
    } | Select-Object @{N="Fecha";E={$_.CreatedTime}}, @{N="Objeto";E={$_.ObjectName}}, @{N="Tipo_Evento";E={$_.EventTypeId}}, @{N="Detalle";E={$_.FullFormattedMessage}} | Sort-Object Fecha -Descending | Select-Object -First 30
    $CuerpoHTML += Format-SectionHTML -Title "2. Eventos Críticos y Acciones de HA (Últimas $HorasIncidente h)" -Data $events -OkMessage "No se encontraron eventos críticos ni fallos de HA."

    Write-Host " [3/7] Tareas fallidas..." -ForegroundColor Gray
    $failedTasks = Get-Task | Where-Object { $_.State -eq "Error" -and $_.StartTime -gt $FechaInicio } |
        Select-Object @{N="Inicio";E={$_.StartTime}}, @{N="Tarea";E={$_.Name}}, @{N="Objeto_ID";E={$_.ObjectId}}, @{N="Descripción";E={$_.Description}}
    $CuerpoHTML += Format-SectionHTML -Title "3. Tareas Fallidas en vCenter (Últimas $HorasIncidente h)" -Data $failedTasks -OkMessage "Sin tareas fallidas en este periodo."

    Write-Host " [4/7] VMs bloqueadas por preguntas..." -ForegroundColor Gray
    $vmQuestions = Get-VM | Where-Object { $null -ne $_.ExtensionData.Runtime.Question } |
        Select-Object @{N="Máquina Virtual";E={$_.Name}}, @{N="Host";E={$_.VMHost.Name}}, @{N="Pregunta_Pendiente";E={$_.ExtensionData.Runtime.Question.Text}}
    $CuerpoHTML += Format-SectionHTML -Title "4. VMs Bloqueadas Esperando Respuesta (VM Questions)" -Data $vmQuestions -OkMessage "No hay VMs bloqueadas."

    Write-Host " [5/7] Carga de CPU y RAM en hosts..." -ForegroundColor Gray
    $hotHosts = Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" } |
        Select-Object @{N="Host";E={$_.Name}}, @{N="CPU_%";E={[math]::Round($_.CpuUsageMhz / $_.CpuTotalMhz * 100, 1)}}, @{N="RAM_%";E={[math]::Round($_.MemoryUsageGB / $_.MemoryTotalGB * 100, 1)}} |
        Where-Object { $_."CPU_%" -gt $UmbralCPUHost -or $_."RAM_%" -gt $UmbralRAMHost }
    $CuerpoHTML += Format-SectionHTML -Title "5. Hosts con Alta Carga (> $UmbralCPUHost% CPU o > $UmbralRAMHost% RAM)" -Data $hotHosts -OkMessage "Uso de CPU y RAM dentro de parámetros normales."

    Write-Host " [6/7] CPU Ready y latencia de disco en VMs..." -ForegroundColor Gray
    $vmsEncendidas = Get-VM | Where-Object { $_.PowerState -eq "PoweredOn" }
    $vmPerfAlerts = @()
    if ($vmsEncendidas) {
        $stats = Get-Stat -Entity $vmsEncendidas -Stat "cpu.ready.summation", "disk.totalLatency.average" -Realtime -MaxSamples 3 -ErrorAction SilentlyContinue
        foreach ($vm in $vmsEncendidas) {
            $readyMs = ($stats | Where-Object { $_.EntityId -eq $vm.Id -and $_.MetricId -eq "cpu.ready.summation" } | Measure-Object Value -Average).Average
            $readyPct = if ($readyMs -and $vm.NumCpu -gt 0) { [math]::Round(($readyMs / (20000 * $vm.NumCpu)) * 100, 2) } else { 0 }
            $latMs = ($stats | Where-Object { $_.EntityId -eq $vm.Id -and $_.MetricId -eq "disk.totalLatency.average" } | Measure-Object Value -Average).Average
            $latMsRound = if ($latMs) { [math]::Round($latMs, 1) } else { 0 }
            if ($readyPct -gt $UmbralCpuReadyPct -or $latMsRound -gt $UmbralLatenciaMs) {
                $vmPerfAlerts += [PSCustomObject]@{ Máquina_Virtual = $vm.Name; Host = $vm.VMHost.Name; vCPUs = $vm.NumCpu; CPU_Ready_Pct = $readyPct; Latencia_Disco_ms = $latMsRound }
            }
        }
    }
    $vmPerfAlerts = $vmPerfAlerts | Sort-Object Latencia_Disco_ms, CPU_Ready_Pct -Descending
    $CuerpoHTML += Format-SectionHTML -Title "6. VMs con Contención de CPU (> $UmbralCpuReadyPct% Ready) o Latencia Disco (> $UmbralLatenciaMs ms)" -Data $vmPerfAlerts -OkMessage "Sin contención de CPU ni latencia elevada en VMs."

    Write-Host " [7/7] Rutas de almacenamiento..." -ForegroundColor Gray
    $badPaths = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        Get-ScsiLun -VmHost $esx -LunType disk | Get-ScsiLunPath | Where-Object { $_.State -ne "Active" -and $_.State -ne "Standby" } |
            Select-Object @{N="Host";E={$esx.Name}}, @{N="Ruta_LUN";E={$_.Name}}, @{N="Estado";E={$_.State}}
    }
    $CuerpoHTML += Format-SectionHTML -Title "7. Rutas de Almacenamiento Degradadas o Caídas" -Data $badPaths -OkMessage "Sin caídas en rutas de almacenamiento."

    $CuerpoHTML += "<h2>8. Recolección de Paquetes de Logs (Support Bundles)</h2>"
    if ($RecolectarLogs) {
        $hostsParaLogs = $hostsReiniciados | Where-Object { $_.ConnectionState -eq "Connected" }
        if ($hostsParaLogs) {
            New-Item -ItemType Directory -Path $CarpetaLogs -Force | Out-Null
            $logsDescargados = foreach ($esx in $hostsParaLogs) {
                Write-Host " -> Descargando logs de $($esx.Name)..." -ForegroundColor Yellow
                $bundle = Get-Log -VMHost $esx -Bundle -DestinationPath $CarpetaLogs
                [PSCustomObject]@{ Host = $esx.Name; Archivo = Split-Path $bundle.Data -Leaf; Ruta = $CarpetaLogs }
            }
            $CuerpoHTML += ($logsDescargados | ConvertTo-Html -Fragment)
        } else {
            $CuerpoHTML += "<div class='info-box'>&#8505; No se detectaron hosts reiniciados en las últimas $HorasIncidente horas para extraer logs.</div>"
        }
    } else {
        $CuerpoHTML += "<div class='info-box'>&#8505; Descarga de bundles de logs omitida.</div>"
    }

    $CuerpoHTML += "<div class='footer'>Generado automáticamente mediante vSphere Admin Toolkit v4</div>"
    $HTMLCompleto = ConvertTo-Html -Head (Get-ReportCSS -PrimaryColor "#8a1f11" -AccentColor "#b52b18") -Body ($CuerpoHTML -join "`n") -Title "vSphere Incident Report" | Out-String
    $HTMLCompleto | Out-File -FilePath $RutaHTML -Encoding UTF8

    Write-Host "`nOK: Informe post-incidente guardado en: $RutaHTML" -ForegroundColor Green
    Send-ToolkitMail -Subject "[vSphere Incident Report] Diagnóstico Post-Incidente - $FechaActual" -HtmlBody $HTMLCompleto
    if ($AbrirNavegador) { Start-Process $RutaHTML }
}

# ==============================================================================
# MÓDULO 4: SECURITY & COMPLIANCE AUDIT
# ==============================================================================
function Invoke-SecurityAudit {
    param ([bool]$AbrirNavegador = $true)
    $FechaTag    = Get-Date -Format 'yyyyMMdd_HHmm'
    $FechaActual = Get-Date -Format 'dd/MM/yyyy HH:mm'
    $CarpetaRun  = Join-Path $CarpetaSalidaBase "04_SecurityAudit_$FechaTag"
    $CarpetaCSV  = Join-Path $CarpetaRun "CSV_Evidencias"
    New-Item -ItemType Directory -Path $CarpetaCSV -Force | Out-Null
    $RutaHTML    = Join-Path $CarpetaRun "vSphere_Security_Audit_$FechaTag.html"

    Write-Host "`nIniciando Auditoría de Seguridad y Cumplimiento..." -ForegroundColor Cyan
    $CuerpoHTML = @()
    $CuerpoHTML += "<h1>Auditoría de Seguridad y Cumplimiento - VMware vSphere</h1>"
    $CuerpoHTML += "<div class='timestamp'><strong>vCenter:</strong> $vCenter &nbsp;|&nbsp; <strong>Fecha:</strong> $FechaActual</div>"

    Write-Host " [1/9] Servicios SSH y ESXi Shell..." -ForegroundColor Gray
    $insecureServices = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        Get-VMHostService -VMHost $esx | Where-Object { ($_.Key -eq "TSM-SSH" -or $_.Key -eq "TSM") -and $_.Running -eq $true } |
            Select-Object @{N="Host";E={$esx.Name}}, @{N="Servicio";E={$_.Key}}, @{N="Activo";E={$_.Running}}, @{N="Política_Inicio";E={$_.Policy}}
    }
    if ($insecureServices) { $insecureServices | Export-Csv -Path (Join-Path $CarpetaCSV "01_SSH_ESXiShell.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "1. Hosts con SSH o ESXi Shell Habilitados" -Data $insecureServices -OkMessage "SSH y ESXi Shell detenidos en todos los hosts."

    Write-Host " [2/9] Lockdown Mode..." -ForegroundColor Gray
    $noLockdown = Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" -and $_.ExtensionData.Config.LockdownMode -eq "lockdownDisabled" } |
        Select-Object @{N="Host";E={$_.Name}}, @{N="Lockdown_Mode";E={$_.ExtensionData.Config.LockdownMode}}
    if ($noLockdown) { $noLockdown | Export-Csv -Path (Join-Path $CarpetaCSV "02_Sin_LockdownMode.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "2. Hosts sin Lockdown Mode" -Data $noLockdown -OkMessage "Todos los hosts tienen Lockdown Mode activo."

    Write-Host " [3/9] Configuración NTP..." -ForegroundColor Gray
    $ntpIssues = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        $ntpService = Get-VMHostService -VMHost $esx | Where-Object { $_.Key -eq "ntpd" }
        $ntpServers = Get-VMHostNtpServer -VMHost $esx
        if ($ntpService.Running -eq $false -or $ntpService.Policy -ne "on" -or -not $ntpServers) {
            [PSCustomObject]@{ Host = $esx.Name; Servicio_Activo = $ntpService.Running; Política_Inicio = $ntpService.Policy; Servidores_NTP = ($ntpServers -join ", ") }
        }
    }
    if ($ntpIssues) { $ntpIssues | Export-Csv -Path (Join-Path $CarpetaCSV "03_Problemas_NTP.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "3. Hosts sin Servicio NTP Activo o Configurado" -Data $ntpIssues -OkMessage "Servicio NTP activo y configurado en todos los hosts."

    Write-Host " [4/9] Syslog remoto..." -ForegroundColor Gray
    $noSyslog = foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        $syslog = (Get-AdvancedSetting -Entity $esx -Name "Syslog.global.logHost").Value
        if ([string]::IsNullOrWhiteSpace($syslog)) { [PSCustomObject]@{ Host = $esx.Name; Syslog_LogHost = "NO CONFIGURADO" } }
    }
    if ($noSyslog) { $noSyslog | Export-Csv -Path (Join-Path $CarpetaCSV "04_Sin_Syslog.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "4. Hosts sin Servidor Syslog Remoto" -Data $noSyslog -OkMessage "Todos los hosts envían logs a Syslog remoto."

    Write-Host " [5/9] Políticas Standard vSwitch..." -ForegroundColor Gray
    $insecureSwitches = Get-VMHost | Get-VirtualSwitch -Standard | Get-SecurityPolicy | Where-Object {
        $_.AllowPromiscuous -eq $true -or $_.MacChanges -eq $true -or $_.ForgedTransmits -eq $true
    } | Select-Object @{N="Host";E={$_.VirtualSwitch.VMHost.Name}}, @{N="vSwitch";E={$_.VirtualSwitch.Name}}, AllowPromiscuous, MacChanges, ForgedTransmits
    if ($insecureSwitches) { $insecureSwitches | Export-Csv -Path (Join-Path $CarpetaCSV "05_vSwitch_Inseguros.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "5. Standard vSwitches con Políticas Permisivas" -Data $insecureSwitches -OkMessage "Políticas de red estándar restrictivas."

    Write-Host " [6/9] Políticas Distributed vSwitch (vDS)..." -ForegroundColor Gray
    $insecureVDS = foreach ($vds in (Get-VDSwitch -ErrorAction SilentlyContinue)) {
        $vdsPol = $vds | Get-VDSecurityPolicy
        if ($vdsPol.AllowPromiscuous -or $vdsPol.MacChanges -or $vdsPol.ForgedTransmits) {
            [PSCustomObject]@{ vDS = $vds.Name; Objeto = "Switch Completo"; AllowPromiscuous = $vdsPol.AllowPromiscuous; MacChanges = $vdsPol.MacChanges; ForgedTransmits = $vdsPol.ForgedTransmits }
        }
        foreach ($vdpg in ($vds | Get-VDPortgroup | Where-Object { $_.IsUplink -eq $false })) {
            $pgPol = $vdpg | Get-VDSecurityPolicy
            if ($pgPol.AllowPromiscuous -or $pgPol.MacChanges -or $pgPol.ForgedTransmits) {
                [PSCustomObject]@{ vDS = $vds.Name; Objeto = "PortGroup: $($vdpg.Name)"; AllowPromiscuous = $pgPol.AllowPromiscuous; MacChanges = $pgPol.MacChanges; ForgedTransmits = $pgPol.ForgedTransmits }
            }
        }
    }
    if ($insecureVDS) { $insecureVDS | Export-Csv -Path (Join-Path $CarpetaCSV "06_vDS_Inseguros.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "6. Distributed Switches (vDS / PortGroups) con Políticas Permisivas" -Data $insecureVDS -OkMessage "Políticas de vDS y PortGroups restrictivas."

    Write-Host " [7/9] Caducidad de certificados SSL..." -ForegroundColor Gray
    $certAlerts = @()
    $FechaLimite = (Get-Date).AddDays($DiasAlertaCert)
    try {
        $tcpClient = New-Object System.Net.Sockets.TcpClient($vCenter, 443)
        $sslStream = New-Object System.Net.Security.SslStream($tcpClient.GetStream(), $false, ({$true}))
        $sslStream.AuthenticateAsClient($vCenter)
        $vcCert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($sslStream.RemoteCertificate)
        $sslStream.Close(); $tcpClient.Close()
        if ($vcCert.NotAfter -lt $FechaLimite) {
            $certAlerts += [PSCustomObject]@{ Servidor = "vCenter ($vCenter)"; Caduca_El = $vcCert.NotAfter.ToString("dd/MM/yyyy"); Días_Restantes = [math]::Round(($vcCert.NotAfter - (Get-Date)).TotalDays, 0) }
        }
    } catch {}
    foreach ($esx in (Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" })) {
        try {
            $certMgr = Get-View -Id $esx.ExtensionData.ConfigManager.CertificateManager
            $pem = $certMgr.CertificateInfo.Certificate
            if ($pem) {
                $cleanPem = $pem -replace "-----BEGIN CERTIFICATE-----", "" -replace "-----END CERTIFICATE-----", "" -replace "\s+", ""
                $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2(,[Convert]::FromBase64String($cleanPem))
                if ($cert.NotAfter -lt $FechaLimite) {
                    $certAlerts += [PSCustomObject]@{ Servidor = $esx.Name; Caduca_El = $cert.NotAfter.ToString("dd/MM/yyyy"); Días_Restantes = [math]::Round(($cert.NotAfter - (Get-Date)).TotalDays, 0) }
                }
            }
        } catch {}
    }
    if ($certAlerts) { $certAlerts | Export-Csv -Path (Join-Path $CarpetaCSV "07_Certificados_SSL.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "7. Certificados SSL Caducados o Próximos a Caducar (< $DiasAlertaCert días)" -Data $certAlerts -OkMessage "Todos los certificados SSL tienen más de $DiasAlertaCert días de vigencia."

    Write-Host " [8/9] Estado de VMware Tools..." -ForegroundColor Gray
    $oldTools = Get-VM | Where-Object { $_.PowerState -eq "PoweredOn" } |
        Select-Object @{N="Máquina Virtual";E={$_.Name}}, @{N="Estado_Tools";E={$_.ExtensionData.Guest.ToolsStatus}}, @{N="Versión";E={$_.ExtensionData.Guest.ToolsVersion}} |
        Where-Object { $_.Estado_Tools -ne "toolsOk" }
    if ($oldTools) { $oldTools | Export-Csv -Path (Join-Path $CarpetaCSV "08_VMwareTools.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "8. VMs Encendidas sin VMware Tools al Día" -Data $oldTools -OkMessage "Todas las VMs encendidas tienen VMware Tools actualizadas."

    Write-Host " [9/9] Permisos de Administrador en vCenter..." -ForegroundColor Gray
    $adminPerms = Get-VIPermission -Entity (Get-Folder -NoRecursion) | Where-Object { $_.Role -eq "Admin" } |
        Select-Object @{N="Usuario_o_Grupo";E={$_.Principal}}, @{N="Rol";E={$_.Role}}, @{N="Es_Grupo";E={$_.IsGroup}}, @{N="Heredado";E={$_.Propagate}}
    if ($adminPerms) { $adminPerms | Export-Csv -Path (Join-Path $CarpetaCSV "09_Permisos_Admin.csv") -NoTypeInformation -Encoding UTF8 }
    $CuerpoHTML += Format-SectionHTML -Title "9. Cuentas con Rol 'Administrator' en la Raíz de vCenter" -Data $adminPerms -OkMessage "Sin permisos de administrador asignados en la raíz."

    $CuerpoHTML += "<div class='footer'>Generado automáticamente mediante vSphere Admin Toolkit v4</div>"
    $HTMLCompleto = ConvertTo-Html -Head (Get-ReportCSS -PrimaryColor "#2c3e50" -AccentColor "#e67e22") -Body ($CuerpoHTML -join "`n") -Title "vSphere Security Audit" | Out-String
    $HTMLCompleto | Out-File -FilePath $RutaHTML -Encoding UTF8

    $ArchivoZIP = "$CarpetaRun.zip"
    Compress-Archive -Path "$CarpetaRun\*" -DestinationPath $ArchivoZIP -Force

    Write-Host "`nOK: Auditoría completada. Paquete ZIP generado en: $ArchivoZIP" -ForegroundColor Green
    Send-ToolkitMail -Subject "[vSphere Security Audit] Informe de Cumplimiento - $(Get-Date -Format 'dd/MM/yyyy')" -HtmlBody $HTMLCompleto -AttachmentPath $ArchivoZIP
    if ($AbrirNavegador) { Start-Process $RutaHTML }
}

# ==============================================================================
# MÓDULO 5: SECURITY AUTO-REMEDIATION
# ==============================================================================
function Invoke-SecurityRemediation {
    param ([bool]$ModoInteractivo = $true, [bool]$ForzarAplicar = $false)

    $DryRun = $true
    if ($ModoInteractivo) {
        Write-Host "`n=================================================================" -ForegroundColor Yellow
        Write-Host "   REMEDIACIÓN AUTOMÁTICA DE SEGURIDAD (HARDENING)" -ForegroundColor Yellow
        Write-Host "=================================================================" -ForegroundColor Yellow
        Write-Host "  [1] Modo Simulación (Dry-Run) - Solo muestra qué se cambiaría" -ForegroundColor Green
        Write-Host "  [2] Aplicar cambios REALES en el entorno" -ForegroundColor Red
        $sel = Read-Host "`nElige modo de ejecución (1 o 2)"

        if ($sel -eq "2") {
            $confirm = Read-Host "ATENCIÓN: Se detendrá SSH/Shell y se restringirán políticas de red. Escribe 'CONFIRMAR' para continuar"
            if ($confirm -eq "CONFIRMAR") {
                $DryRun = $false
            } else {
                Write-Host "Operación cancelada. Volviendo al menú..." -ForegroundColor Yellow
                return
            }
        }
    } else {
        $DryRun = (-not $ForzarAplicar)
    }

    $FechaTag   = Get-Date -Format 'yyyyMMdd_HHmm'
    $CarpetaRun = Join-Path $CarpetaSalidaBase "05_SecurityRemediation_$FechaTag"
    New-Item -ItemType Directory -Path $CarpetaRun -Force | Out-Null
    $LogFile    = Join-Path $CarpetaRun "Remediation_Log_$FechaTag.txt"

    Start-Transcript -Path $LogFile -Append | Out-Null

    if ($DryRun) {
        Write-Host "`n>>> MODO SIMULACIÓN (DRY-RUN): No se aplicarán cambios reales <<<" -ForegroundColor Yellow
    } else {
        Write-Host "`n>>> MODO EJECUCIÓN REAL: Aplicando endurecimiento de seguridad <<<" -ForegroundColor Red
    }

    $hostsConectados = Get-VMHost | Where-Object { $_.ConnectionState -eq "Connected" }

    Write-Host "`n[1/5] DETENIENDO SSH Y ESXI SHELL" -ForegroundColor Cyan
    foreach ($esx in $hostsConectados) {
        $servicios = Get-VMHostService -VMHost $esx | Where-Object { $_.Key -eq "TSM-SSH" -or $_.Key -eq "TSM" }
        foreach ($srv in $servicios) {
            if ($srv.Running -eq $true -or $srv.Policy -ne "off") {
                if ($DryRun) {
                    Write-Host " [DRY-RUN] $($esx.Name): Se detendría '$($srv.Key)' y política -> 'off'" -ForegroundColor Yellow
                } else {
                    if ($srv.Running) { Stop-VMHostService -HostService $srv -Confirm:$false | Out-Null }
                    Set-VMHostService -HostService $srv -Policy "off" | Out-Null
                    Write-Host " [APLICADO] $($esx.Name): '$($srv.Key)' detenido y deshabilitado." -ForegroundColor Green
                }
            }
        }
    }

    Write-Host "`n[2/5] ACTIVANDO LOCKDOWN MODE (NORMAL)" -ForegroundColor Cyan
    foreach ($esx in $hostsConectados) {
        $hostView = $esx.ExtensionData
        if ($hostView.Config.LockdownMode -eq "lockdownDisabled") {
            if ($DryRun) {
                Write-Host " [DRY-RUN] $($esx.Name): Se activaría Lockdown Mode ('lockdownNormal')" -ForegroundColor Yellow
            } else {
                $hostAccessMgr = Get-View -Id $hostView.ConfigManager.HostAccessManager
                $hostAccessMgr.ChangeLockdownMode("lockdownNormal")
                Write-Host " [APLICADO] $($esx.Name): Lockdown Mode activado." -ForegroundColor Green
            }
        }
    }

    Write-Host "`n[3/5] CONFIGURANDO SERVIDORES NTP Y DEMONIO NTPD" -ForegroundColor Cyan
    foreach ($esx in $hostsConectados) {
        $currentNtp = Get-VMHostNtpServer -VMHost $esx
        $ntpService = Get-VMHostService -VMHost $esx | Where-Object { $_.Key -eq "ntpd" }
        $faltanServers = $NtpServers | Where-Object { $_ -notin $currentNtp }

        if ($faltanServers -or -not $ntpService.Running -or $ntpService.Policy -ne "on") {
            if ($DryRun) {
                Write-Host " [DRY-RUN] $($esx.Name): Se configurarían NTP ($($NtpServers -join ', ')) e inicio 'on'" -ForegroundColor Yellow
            } else {
                if ($faltanServers) { Add-VMHostNtpServer -VMHost $esx -NtpServer $faltanServers -ErrorAction SilentlyContinue | Out-Null }
                Get-VMHostFirewallException -VMHost $esx -Name "NTP client" | Set-VMHostFirewallException -Enabled $true | Out-Null
                Set-VMHostService -HostService $ntpService -Policy "on" | Out-Null
                Restart-VMHostService -HostService $ntpService -Confirm:$false | Out-Null
                Write-Host " [APLICADO] $($esx.Name): NTP configurado y en ejecución." -ForegroundColor Green
            }
        }
    }

    Write-Host "`n[4/5] CONFIGURANDO SYSLOG REMOTO" -ForegroundColor Cyan
    foreach ($esx in $hostsConectados) {
        $syslogSetting = Get-AdvancedSetting -Entity $esx -Name "Syslog.global.logHost"
        if ([string]::IsNullOrWhiteSpace($syslogSetting.Value)) {
            if ($DryRun) {
                Write-Host " [DRY-RUN] $($esx.Name): Se configuraría Syslog -> $SyslogTarget" -ForegroundColor Yellow
            } else {
                Set-AdvancedSetting -AdvancedSetting $syslogSetting -Value $SyslogTarget -Confirm:$false | Out-Null
                $esxcli = Get-EsxCli -VMHost $esx -V2
                $esxcli.system.syslog.reload.Invoke() | Out-Null
                Write-Host " [APLICADO] $($esx.Name): Syslog remoto configurado." -ForegroundColor Green
            }
        }
    }

    Write-Host "`n[5/5] RESTRINGIENDO POLÍTICAS INSEGURAS EN VSWITCH Y VDS (Exclusión: '$ExcluirRedesRegex')" -ForegroundColor Cyan
    foreach ($vsw in (Get-VMHost | Get-VirtualSwitch -Standard)) {
        if ($vsw.Name -match $ExcluirRedesRegex) {
            Write-Host " [OMITIDO] Standard vSwitch '$($vsw.Name)' en $($vsw.VMHost.Name) coincide con exclusión." -ForegroundColor Gray
            continue
        }
        $pol = $vsw | Get-SecurityPolicy
        if ($pol.AllowPromiscuous -or $pol.MacChanges -or $pol.ForgedTransmits) {
            if ($DryRun) {
                Write-Host " [DRY-RUN] $($vsw.VMHost.Name) - vSwitch '$($vsw.Name)': Se establecería Reject en Promiscuous/MAC/Forged" -ForegroundColor Yellow
            } else {
                $pol | Set-SecurityPolicy -AllowPromiscuous $false -MacChanges $false -ForgedTransmits $false -Confirm:$false | Out-Null
                Write-Host " [APLICADO] $($vsw.VMHost.Name) - vSwitch '$($vsw.Name)': Políticas restringidas." -ForegroundColor Green
            }
        }
    }

    foreach ($vds in (Get-VDSwitch -ErrorAction SilentlyContinue)) {
        if ($vds.Name -match $ExcluirRedesRegex) {
            Write-Host " [OMITIDO] vDS '$($vds.Name)' coincide con exclusión." -ForegroundColor Gray
            continue
        }
        $vdsPol = $vds | Get-VDSecurityPolicy
        if ($vdsPol.AllowPromiscuous -or $vdsPol.MacChanges -or $vdsPol.ForgedTransmits) {
            if ($DryRun) {
                Write-Host " [DRY-RUN] vDS '$($vds.Name)': Se establecería Reject a nivel de switch" -ForegroundColor Yellow
            } else {
                $vdsPol | Set-VDSecurityPolicy -AllowPromiscuous $false -MacChanges $false -ForgedTransmits $false -Confirm:$false | Out-Null
                Write-Host " [APLICADO] vDS '$($vds.Name)': Políticas restringidas." -ForegroundColor Green
            }
        }

        foreach ($vdpg in ($vds | Get-VDPortgroup | Where-Object { $_.IsUplink -eq $false })) {
            if ($vdpg.Name -match $ExcluirRedesRegex) {
                Write-Host " [OMITIDO] PortGroup '$($vdpg.Name)' coincide con exclusión." -ForegroundColor Gray
                continue
            }
            $pgPol = $vdpg | Get-VDSecurityPolicy
            if ($pgPol.AllowPromiscuous -or $pgPol.MacChanges -or $pgPol.ForgedTransmits) {
                if ($DryRun) {
                    Write-Host " [DRY-RUN] vDS '$($vds.Name)' -> PortGroup '$($vdpg.Name)': Se establecería Reject" -ForegroundColor Yellow
                } else {
                    $pgPol | Set-VDSecurityPolicy -AllowPromiscuous $false -MacChanges $false -ForgedTransmits $false -Confirm:$false | Out-Null
                    Write-Host " [APLICADO] vDS '$($vds.Name)' -> PortGroup '$($vdpg.Name)': Políticas restringidas." -ForegroundColor Green
                }
            }
        }
    }

    Stop-Transcript | Out-Null
    Write-Host "`nProceso finalizado. Registro guardado en: $LogFile" -ForegroundColor Green
}

# ==============================================================================
# PUNTO DE ENTRADA (MODO CLI DESATENDIDO O MENÚ INTERACTIVO)
# ==============================================================================
Write-Host "Configuración cargada desde: $ConfigCargadoDesde" -ForegroundColor Gray
Write-Host "Conectando a $vCenter..." -ForegroundColor Cyan
Connect-VIServer -Server $vCenter -ErrorAction Stop | Out-Null

if ($Modo -ne "Menu") {
    switch ($Modo) {
        "Daily"          { Invoke-DailyHealthCheck -AbrirNavegador $false }
        "PreMaintenance" { Invoke-PreMaintenanceCheck }
        "Incident"       { Invoke-IncidentTroubleshooting -AbrirNavegador $false -ForzarLogs ([bool]$DescargarLogs) }
        "Audit"          { Invoke-SecurityAudit -AbrirNavegador $false }
        "Remediate"      { Invoke-SecurityRemediation -ModoInteractivo $false -ForzarAplicar ([bool]$AplicarCambios) }
    }
    Disconnect-VIServer -Server * -Confirm:$false -ErrorAction SilentlyContinue
    exit 0
}

do {
    Clear-Host
    Write-Host "=================================================================" -ForegroundColor Cyan
    Write-Host "            VMWARE VSPHERE ADMIN TOOLKIT v4 (PowerCLI)           " -ForegroundColor Cyan
    Write-Host "=================================================================" -ForegroundColor Cyan
    Write-Host "  vCenter conectado : $vCenter" -ForegroundColor Gray
    Write-Host "  Configuración     : $ConfigCargadoDesde" -ForegroundColor Gray
    Write-Host "  Carpeta de salida : $CarpetaSalidaBase" -ForegroundColor Gray
    Write-Host "-----------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "  [1] Daily Morning Health Check     (Informe HTML + Backups/NTP)" -ForegroundColor White
    Write-Host "  [2] Pre-Maintenance Validation     (Respaldo ESXi/vDS + Bloqueos)" -ForegroundColor White
    Write-Host "  [3] Post-Incident Troubleshooting  (HTML + CPU Ready + Logs)" -ForegroundColor White
    Write-Host "  [4] Security & Compliance Audit    (HTML + vDS + Certs SSL + ZIP)" -ForegroundColor White
    Write-Host "  [5] Security Auto-Remediation      (Hardening SSH/Lockdown/Red)" -ForegroundColor Magenta
    Write-Host "  [6] Cambiar servidor vCenter" -ForegroundColor Yellow
    Write-Host "  [Q] Salir y desconectar" -ForegroundColor Red
    Write-Host "=================================================================" -ForegroundColor Cyan

    $opcion = Read-Host "`nSelecciona una opción"

    switch ($opcion.ToUpper()) {
        "1" { Invoke-DailyHealthCheck -AbrirNavegador $true; Read-Host "`nPulsa ENTER para volver al menú" }
        "2" { Invoke-PreMaintenanceCheck; Read-Host "`nPulsa ENTER para volver al menú" }
        "3" { Invoke-IncidentTroubleshooting -AbrirNavegador $true; Read-Host "`nPulsa ENTER para volver al menú" }
        "4" { Invoke-SecurityAudit -AbrirNavegador $true; Read-Host "`nPulsa ENTER para volver al menú" }
        "5" { Invoke-SecurityRemediation -ModoInteractivo $true; Read-Host "`nPulsa ENTER para volver al menú" }
        "6" {
            Disconnect-VIServer -Server $vCenter -Confirm:$false -ErrorAction SilentlyContinue
            $vCenter = Read-Host "Introduce el nuevo FQDN o IP de vCenter"
            Connect-VIServer -Server $vCenter -ErrorAction Stop | Out-Null
        }
        "Q" { Write-Host "`nCerrando sesiones de vCenter..." -ForegroundColor Cyan }
        default { Write-Warning "Opción no válida."; Start-Sleep -Seconds 1 }
    }
} while ($opcion.ToUpper() -ne "Q")

Disconnect-VIServer -Server * -Confirm:$false -ErrorAction SilentlyContinue
Write-Host "Sesión cerrada correctamente." -ForegroundColor Green

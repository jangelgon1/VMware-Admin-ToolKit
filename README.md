# VMware vSphere Admin Toolkit (PowerCLI)

[![PowerShell Syntax & PSScriptAnalyzer](https://github.com/jangelgon1/vSphere-Admin-Toolkit/actions/workflows/powershell-lint.yml/badge.svg)](https://github.com/jangelgon1/vSphere-Admin-Toolkit/actions/workflows/powershell-lint.yml)
[![Latest Release](https://img.shields.io/github/v/release/jangelgon1/vSphere-Admin-Toolkit?label=Release&color=005073)](https://github.com/jangelgon1/vSphere-Admin-Toolkit/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerCLI](https://img.shields.io/badge/VMware-PowerCLI-005073.svg)](https://developer.broadcom.com/powercli)

Herramienta unificada en PowerShell / VMware PowerCLI para la administración diaria, validación de mantenimientos, diagnóstico post-incidente y auditoría/remediación de seguridad en entornos VMware vCenter y ESXi.

## Características principales

El script principal (`vSphere_Admin_Toolkit_v4.ps1`) carga automáticamente un archivo de configuración externo (`config.psd1`) y funciona tanto mediante un **menú interactivo en consola** como mediante **parámetros por línea de comandos (CLI)** para automatización en el Programador de tareas de Windows:

1. **Daily Morning Health Check (`-Modo Daily`)**: Genera un informe visual en HTML (con envío opcional por correo) revisando alarmas activas, estado de hosts, sensores de hardware, capacidad de datastores, rutas SCSI (*multipathing*), sincronización NTP, snapshots antiguos, backups en notas/atributos y estado de HA/DRS.
2. **Pre-Maintenance Validation (`-Modo PreMaintenance`)**: Exporta respaldos de configuración de hosts ESXi (`.tgz`), *Distributed Virtual Switches* (`.zip`) e IPs *VMkernel*, detecta bloqueos de vMotion (ISOs, discos locales, *PCI Passthrough*, USB, RDM, reglas DRS), verifica capacidad N-1 y genera una guía rápida de *rollback*.
3. **Post-Incident Troubleshooting (`-Modo Incident`)**: Analiza reinicios recientes de ESXi, eventos críticos de HA/APD/PDL, tareas fallidas, *VM Questions*, contención de CPU (`CPU Ready %`) y latencia de disco en tiempo real, con descarga opcional de paquetes de soporte (`vm-support`).
4. **Security & Compliance Audit (`-Modo Audit`)**: Audita servicios SSH/ESXi Shell, *Lockdown Mode*, NTP, Syslog remoto, políticas de seguridad en *Standard* y *Distributed vSwitches* (`vDS`), caducidad de certificados SSL, estado de *VMware Tools* y permisos de administrador.
5. **Security Auto-Remediation (`-Modo Remediate`)**: Aplica endurecimiento (*hardening*) sobre los hallazgos de seguridad con modo simulación (`Dry-Run`) por defecto y exclusiones configurables para redes especiales (IDS/IPS/SPAN).

## Requisitos previos

* **PowerShell** 5.1 o PowerShell 7+
* **Módulo VMware PowerCLI** instalado (`Install-Module -Name VMware.PowerCLI -Scope CurrentUser`)
* **Permisos en vCenter**:
  * Rol **Read-Only** para los modos `Daily`, `PreMaintenance`, `Incident` y `Audit`.
  * Rol **Administrator** para `Remediate` y para descargar respaldos de firmware ESXi en `PreMaintenance`.

## Instalación y configuración inicial

1. Clona este repositorio en tu servidor de administración (por ejemplo, `C:\Scripts\`):

```bash
git clone https://github.com/jangelgon1/vSphere-Admin-Toolkit.git
```

2. Copia la plantilla `config.example.psd1` como `config.psd1` en la misma carpeta que `vSphere_Admin_Toolkit_v4.ps1` y edita los parámetros con los datos reales de tu entorno (vCenter, SMTP, NTP, Syslog y umbrales). El archivo `config.psd1` está bloqueado en `.gitignore` para no exponer datos internos en GitHub.
3. *(Opcional)* Si vas a programar tareas desatendidas, almacena las credenciales de vCenter de forma cifrada bajo el usuario que ejecutará la tarea:

```powershell
New-VICredentialStoreItem -Host "vcenter.tudominio.local" -User "dominio\usuario_lectura" -Password "TuPassword"
```

## Uso

### Modo interactivo
Ejecuta el script sin parámetros para cargar `config.psd1` y abrir el menú en consola:

```powershell
.\vSphere_Admin_Toolkit_v4.ps1
```

### Ejecución desatendida (CLI / Tareas programadas)

```powershell
# Revisión diaria matutina usando config.psd1 y enviando informe HTML por correo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Scripts\vSphere_Admin_Toolkit_v4.ps1" -Modo Daily -EnviarCorreo

# Validación previa a ventana de mantenimiento
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Scripts\vSphere_Admin_Toolkit_v4.ps1" -Modo PreMaintenance

# Diagnóstico post-incidente descargando paquetes de logs de hosts reiniciados
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Scripts\vSphere_Admin_Toolkit_v4.ps1" -Modo Incident -DescargarLogs

# Auditoría mensual en un segundo vCenter con un archivo de configuración específico
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Scripts\vSphere_Admin_Toolkit_v4.ps1" -Modo Audit -ConfigPath "C:\Scripts\config_dr.psd1" -EnviarCorreo

# Remediación de seguridad en modo simulación (Dry-Run)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Scripts\vSphere_Admin_Toolkit_v4.ps1" -Modo Remediate
```

### Parámetros disponibles

| Parámetro | Valores / Tipo | Descripción |
| :--- | :--- | :--- |
| `-Modo` | `Menu`, `Daily`, `PreMaintenance`, `Incident`, `Audit`, `Remediate` | Selecciona el módulo a ejecutar (por defecto: `Menu`). |
| `-vCenter` | `String` | FQDN o IP del servidor vCenter destino (prevalece sobre `config.psd1`). |
| `-CarpetaSalidaBase` | `String` | Ruta local donde se guardan informes HTML, CSVs y respaldos. |
| `-ConfigPath` | `String` | Ruta a un archivo de configuración `.psd1` alternativo (por defecto: `config.psd1`). |
| `-EnviarCorreo` | `Switch` | Envía el informe HTML resultante por correo electrónico. |
| `-DescargarLogs` | `Switch` | En modo `Incident`, descarga los `vm-support` sin confirmación. |
| `-AplicarCambios` | `Switch` | En modo `Remediate`, aplica cambios reales (omite `Dry-Run`). |

## Documentación e historial de cambios

* **Guía Rápida Operativa:** Consulta [`vSphere_Admin_Toolkit_v4_Guia_Rapida.pdf`](vSphere_Admin_Toolkit_v4_Guia_Rapida.pdf) para ver el resumen de controles, permisos y comandos de recuperación de emergencia (*rollback*).
* **Historial de Versiones:** Consulta [`CHANGELOG.md`](CHANGELOG.md) para revisar las novedades y cambios de cada versión.

## Licencia

Este proyecto se distribuye bajo la licencia **MIT** (`Copyright (c) 2026 jangelgon1`). Consulta el archivo `LICENSE` para más detalles.

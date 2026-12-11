# Changelog

Todos los cambios notables en este proyecto serán documentados en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/),
y este proyecto adhiere a [Semantic Versioning](https://semver.org/lang/es/).

## [Unreleased]

### Planificado
- Comprobación de salud y espacio en datastores vSAN.
- Verificación de estado de replicación (vSphere Replication / SRM).

---

## [1.0.0] - 2026-12-11

### Añadido (Added)
- **Script unificado (`vSphere_Admin_Toolkit_v4.ps1`):** Menú interactivo en consola con soporte completo de ejecución desatendida mediante parámetros CLI (`-Modo`, `-vCenter`, `-CarpetaSalidaBase`, `-ConfigPath`, `-EnviarCorreo`, `-DescargarLogs`, `-AplicarCambios`).
- **Configuración externa (`config.example.psd1`):** Carga automática de `config.psd1` mediante `Import-PowerShellDataFile` con soporte multi-entorno y prioridad para parámetros explícitos de CLI.
- **Módulo 1 — Daily Morning Health Check (`-Modo Daily`):** Informe HTML con envío opcional por SMTP que valida alarmas activas, estado de hosts ESXi, sensores de hardware, espacio en datastores, rutas SCSI (*multipathing*), sincronización NTP, snapshots antiguos, estado de backups en notas/atributos y estado de HA/DRS.
- **Módulo 2 — Pre-Maintenance Validation (`-Modo PreMaintenance`):** Respaldo automático de configuración de hosts ESXi (`.tgz`), *Distributed Virtual Switches* (`.zip`) e interfaces VMkernel; detección de bloqueos de vMotion (ISOs, discos locales, *PCI Passthrough*, USB, RDM, reglas DRS), evaluación de capacidad N-1 y generación de guía de *rollback*.
- **Módulo 3 — Post-Incident Troubleshooting (`-Modo Incident`):** Informe HTML con reinicios recientes de ESXi, eventos críticos de HA/APD/PDL, tareas fallidas, *VM Questions*, contención de CPU (`CPU Ready %`), latencia de disco en tiempo real y descarga opcional de paquetes `vm-support`.
- **Módulo 4 — Security & Compliance Audit (`-Modo Audit`):** Auditoría de SSH/ESXi Shell, *Lockdown Mode*, NTP, Syslog remoto, políticas de seguridad en *Standard* y *Distributed vSwitches* (`vDS`), caducidad de certificados SSL, estado de *VMware Tools* y permisos de administrador (exportado en HTML y paquete ZIP con evidencias CSV).
- **Módulo 5 — Security Auto-Remediation (`-Modo Remediate`):** Endurecimiento automático (*hardening*) con modo simulación (`Dry-Run`) por defecto, confirmación explícita para cambios reales y exclusiones configurables por expresión regular (`ExcluirRedesRegex`).
- **Documentación y automatización CI/CD:** Guía rápida operativa en PDF (`vSphere_Admin_Toolkit_v4_Guia_Rapida.pdf`), `README.md`, licencia MIT (`LICENSE`), `.gitignore` y flujos de GitHub Actions para validación con *PSScriptAnalyzer* (`powershell-lint.yml`) y publicación automática de *Releases* (`release.yml`).

## 🚀 VMware vSphere Admin Toolkit v4 (`v1.0.0`)

Primera versión estable de **VMware vSphere Admin Toolkit**, una herramienta unificada en PowerShell / VMware PowerCLI para automatizar la revisión diaria, validación de ventanas de mantenimiento, diagnóstico post-incidente y auditoría/remediación de seguridad en entornos VMware vCenter y ESXi.

---

### ✨ Características incluidas en esta versión

* **Menú Interactivo y Ejecución CLI (`-Modo`):** Funciona tanto mediante consola interactiva como de forma desatendida para el Programador de tareas de Windows (`Daily`, `PreMaintenance`, `Incident`, `Audit` y `Remediate`).
* **Configuración Externa (`config.psd1` / `-ConfigPath`):** Carga automática de parámetros del entorno (vCenter, SMTP, NTP, Syslog y umbrales) sin modificar el código fuente, con soporte multi-entorno.
* **1. Daily Morning Health Check (`-Modo Daily`):** Informe HTML (con envío opcional por correo) de alarmas activas, estado de hosts, sensores hardware, capacidad de datastores, rutas SCSI (*multipathing*), NTP, snapshots antiguos, backups en notas/atributos y estado de HA/DRS.
* **2. Pre-Maintenance Validation (`-Modo PreMaintenance`):** Respaldo de firmware ESXi (`.tgz`), *Distributed Virtual Switches* (`.zip`) e IPs *VMkernel*, detección de bloqueos de vMotion (ISOs, discos locales, *PCI Passthrough*, USB, RDM, reglas DRS), evaluación de capacidad N-1 y guía rápida de *rollback*.
* **3. Post-Incident Troubleshooting (`-Modo Incident`):** Informe HTML con reinicios recientes de ESXi, eventos críticos de HA/APD/PDL, tareas fallidas, *VM Questions*, métricas en tiempo real (`CPU Ready %` y latencia de disco) y descarga opcional de paquetes `vm-support`.
* **4. Security & Compliance Audit (`-Modo Audit`):** Auditoría de SSH/ESXi Shell, *Lockdown Mode*, NTP, Syslog remoto, políticas en *Standard* y *Distributed vSwitches* (`vDS`), caducidad de certificados SSL, *VMware Tools* y permisos de administrador (exportado en HTML + ZIP con CSVs).
* **5. Security Auto-Remediation (`-Modo Remediate`):** Endurecimiento automático (*hardening*) con modo simulación (`Dry-Run`) por defecto y exclusiones configurables para redes especiales (`IDS|IPS|Promiscuous|SPAN`).

---

### 📦 Contenido del paquete

* `vSphere_Admin_Toolkit_v4.ps1` — Script principal unificado (UTF-8 con BOM).
* `vSphere_Admin_Toolkit_v4_Guia_Rapida.pdf` — Hoja de referencia rápida de operaciones, parámetros CLI y comandos de *rollback*.
* `config.example.psd1` — Plantilla de configuración externa.
* `README.md` y `LICENSE` — Documentación completa y licencia MIT.

---

### ⚡ Inicio rápido

1. Descarga y descomprime **`vSphere_Admin_Toolkit_v1.0.0.zip`** (o descarga el script `.ps1` y la guía `.pdf` individualmente más abajo).
2. Copia `config.example.psd1` como `config.psd1` en la misma carpeta y ajusta los datos de tu vCenter.
3. Ejecuta `.\vSphere_Admin_Toolkit_v4.ps1` en una consola con **VMware PowerCLI** instalado.


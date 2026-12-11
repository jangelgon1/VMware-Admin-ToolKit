# Política de Seguridad (Security Policy)

## 🛡️ Versiones soportadas

Las actualizaciones de seguridad y correcciones de errores se aplican únicamente sobre la última versión estable publicada en el repositorio:

| Versión | Soportada          |
| ------- | ------------------ |
| 1.0.x   | :white_check_mark: |
| < 1.0   | :x:                |

---

## 🚨 Reporte responsable de vulnerabilidades

La seguridad de las infraestructuras de virtualización es crítica. Si descubres una vulnerabilidad de seguridad, una exposición involuntaria de credenciales o un fallo lógico en el módulo de remediación (`-Modo Remediate`) que pueda afectar a la disponibilidad o integridad de un entorno VMware vSphere, **por favor no abras un Issue público**.

En su lugar, repórtalo de forma privada siguiendo estos pasos:

1. **Private Vulnerability Reporting (GitHub):** Dirígete a la pestaña **Security** del repositorio [`VMware-Admin-ToolKit`](https://github.com/jangelgon1/VMware-Admin-ToolKit/security) y selecciona **"Report a vulnerability"** para abrir un aviso privado directamente con el mantenedor (`@jangelgon1`).
2. **Información recomendada en el reporte:**
   * Versión exacta del script (`vSphere_Admin_Toolkit_v4.ps1`) y versión de PowerCLI / vCenter utilizada.
   * Descripción detallada del problema y su impacto potencial (por ejemplo, manejo de credenciales, inyección de parámetros o cambios no deseados en el entorno).
   * Pasos para reproducir el comportamiento (utilizando siempre datos anonimizados).

### Compromiso de respuesta
* **Confirmación de recepción:** En un plazo máximo de **72 horas**.
* **Evaluación y mitigación:** Se analizará el impacto y se publicará una corrección mediante una nueva versión parcheada (`v1.0.x`) lo antes posible, acreditando el descubrimiento si el investigador así lo desea.

---

## 🔐 Buenas prácticas de seguridad recomendadas

Al desplegar esta herramienta en producción, se recomienda seguir estas medidas de endurecimiento:

* **Principio de mínimo privilegio:** Utiliza una cuenta de servicio dedicada en vCenter con rol **Read-Only** para las tareas programadas de monitorización (`Daily`, `PreMaintenance`, `Incident` y `Audit`). Reserva el rol **Administrator** exclusivamente para ejecuciones puntuales de respaldo de firmware o remediación.
* **Almacenamiento cifrado de credenciales:** Evita escribir contraseñas en texto plano. Utiliza el almacén cifrado nativo de PowerCLI (`New-VICredentialStoreItem`) vinculado al usuario de servicio de Windows que ejecuta el script.
* **Protección de archivos locales:** Asegura mediante listas de control de acceso (ACLs NTFS) tanto el archivo `config.psd1` como las carpetas de salida (`C:\Temp\vSphere_Toolkit`), ya que los respaldos de configuración de hosts ESXi (`.tgz`) contienen información sensible de red y sistema.
* **Validación previa (`Dry-Run`):** Ejecuta siempre `-Modo Remediate` en modo simulación antes de aplicar cambios reales (`-AplicarCambios`) en clusters productivos.

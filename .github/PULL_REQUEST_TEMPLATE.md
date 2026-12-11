## 📝 Descripción de los cambios

Describe de forma clara y concisa qué problema resuelve este Pull Request o qué nueva funcionalidad añade a **VMware vSphere Admin Toolkit**.

* **Issue relacionado:** # (indica el número de issue, si aplica)

---

## 🔧 Tipo de cambio

Marca con una `x` las opciones que correspondan:

- [ ] 🐛 **Corrección de errores (Bug fix):** Soluciona un fallo sin romper la compatibilidad actual.
- [ ] ✨ **Nueva funcionalidad (Feature):** Añade un nuevo control operativo, parámetro CLI o mejora.
- [ ] 💥 **Cambio incompatible (Breaking change):** Modifica parámetros existentes o la estructura de `config.psd1`.
- [ ] 📚 **Documentación:** Actualizaciones en `README.md`, `CHANGELOG.md` o en la guía rápida PDF.
- [ ] ⚙️ **CI/CD o mantenimiento:** Cambios en workflows de GitHub Actions o refactorización interna.

---

## 🧪 Entorno de pruebas

Indica en qué versiones has validado los cambios antes de abrir el PR:

* **Versión de PowerShell:** (ej. `5.1` / `7.4`)
* **Versión de VMware PowerCLI:** (ej. `13.2`)
* **Versión de vCenter / ESXi:** (ej. `vSphere 8.0 U2` / `Laboratorio` / `Simulación`)
* **Modos probados:** (ej. `Menu`, `Daily`, `PreMaintenance`, `Incident`, `Audit`, `Remediate -DryRun`)

---

## ✅ Lista de verificación (Checklist)

Antes de solicitar revisión, asegúrate de cumplir los siguientes puntos:

- [ ] El código pasa la validación sintáctica y de **PSScriptAnalyzer** sin errores (`powershell-lint.yml`).
- [ ] Se mantiene la codificación **UTF-8 con BOM** en los archivos `.ps1` y `.psd1` para preservar caracteres especiales.
- [ ] **Seguridad:** No se han incluido IPs reales, nombres de servidores internos (`FQDN`), usuarios ni contraseñas en el código ni en los ejemplos.
- [ ] Si se han añadido nuevos parámetros de configuración, se ha actualizado la plantilla `config.example.psd1`.
- [ ] Se ha actualizado `README.md` y/o `CHANGELOG.md` (en la sección `[Unreleased]`) reflejando los cambios.

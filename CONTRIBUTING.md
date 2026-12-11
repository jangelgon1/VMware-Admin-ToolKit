# Guía de Contribución (Contributing)

¡Gracias por tu interés en contribuir a **VMware vSphere Admin Toolkit**! Las mejoras en los controles operativos, correcciones de errores, nuevos chequeos de auditoría y mejoras en la documentación son siempre bienvenidas.

## 📋 Cómo contribuir

1. **Revisa las incidencias abiertas:** Antes de empezar a programar, comprueba en la pestaña [Issues](https://github.com/jangelgon1/VMware-Admin-ToolKit/issues) si ya existe un reporte o propuesta similar.
2. **Haz un Fork del repositorio:** Crea una bifurcación en tu cuenta de GitHub y clónala localmente.
3. **Crea una rama descriptiva:** Trabaja siempre sobre una rama nueva creada desde `main`:
   * `feature/nombre-mejora` (para nuevas funciones o controles PowerCLI)
   * `fix/descripcion-error` (para corrección de fallos)
   * `docs/descripcion-cambio` (para documentación)
4. **Prueba tus cambios:** Valida el script tanto en modo interactivo (`Menu`) como desatendido (`-Modo ...`), especialmente si el cambio afecta a `Remediate` (usando siempre el modo simulación `Dry-Run` primero).
5. **Abre un Pull Request:** Envía tu PR hacia la rama `main` completando la plantilla correspondiente.

---

## 🛠️ Estándares de código y estilo PowerShell

Para mantener la coherencia, legibilidad y seguridad del código en todo el repositorio, sigue estas normas:

* **Codificación de archivos:** Guarda todos los scripts `.ps1` y plantillas `.psd1` en **UTF-8 con BOM** para evitar problemas con tildes y caracteres especiales en Windows PowerShell 5.1.
* **Verbos aprobados:** Utiliza los verbos estándar de PowerShell (`Get-Verb`) al nombrar funciones auxiliares (por ejemplo, `Invoke-`, `Get-`, `Format-`, `Send-`).
* **Análisis estático (`PSScriptAnalyzer`):** Todo Pull Request ejecuta automáticamente `.github/workflows/powershell-lint.yml`. Asegúrate de no introducir errores de sintaxis ni advertencias de análisis estático. Puedes comprobarlo localmente antes de subir tus cambios:
  ```powershell
  Invoke-ScriptAnalyzer -Path .Sphere_Admin_Toolkit_v4.ps1 -ExcludeRule PSAvoidUsingWriteHost, PSUseShouldProcessForStateChangingFunctions, PSAvoidUsingPlainTextForPassword
  ```
* **Configuración externa:** Si añades un nuevo umbral, exclusión o parámetro configurable, decláralo con un valor por defecto seguro en el script y añádelo también en `config.example.psd1`.
* **Retrocompatibilidad CLI:** Mantén la compatibilidad con los parámetros de línea de comandos existentes para no romper tareas programadas de otros administradores.

---

## 🔒 Seguridad y privacidad

* **Nunca subas datos reales de infraestructura:** No incluyas direcciones IP internas, nombres de dominio (`FQDN`), nombres de servidores reales, usuarios ni contraseñas en el código, ejemplos o capturas de pantalla.
* **Archivo `config.psd1`:** Utiliza únicamente nombres genéricos (como `vcenter.tudominio.local`) en `config.example.psd1`.

---

## 📝 Documentación

* Si añades un nuevo módulo, parámetro CLI o control relevante, documenta el cambio en `README.md` y añade una entrada en la sección `[Unreleased]` de `CHANGELOG.md`.

¡Gracias por ayudar a hacer esta herramienta más útil para la comunidad de administración de sistemas y virtualización!

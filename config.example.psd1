@{
    # ==========================================================================
    # PLANTILLA DE CONFIGURACIÓN - VSPHERE ADMIN TOOLKIT
    # ==========================================================================
    # Instrucciones:
    # 1. Copia este archivo como 'config.psd1' en la misma carpeta del script.
    # 2. Edita los valores con los datos reales de tu entorno.
    # 3. 'config.psd1' está excluido en .gitignore para evitar subir datos
    #    sensibles a GitHub.
    # ==========================================================================

    # Conexión y rutas
    vCenter             = "vcenter.tudominio.local"
    CarpetaSalidaBase   = "C:\Temp\vSphere_Toolkit"

    # Umbrales operativos (Daily & Incident)
    MinDatastoreFreePct = 15
    MaxSnapshotDays     = 3
    MaxBackupDays       = 2
    ExcluirVMsBackup    = "vCLS*|Veeam*|Proxy*"
    HorasIncidente      = 24
    UmbralCPUHost       = 85
    UmbralRAMHost       = 85
    UmbralCpuReadyPct   = 5.0
    UmbralLatenciaMs    = 20

    # Seguridad y Remediación (Audit & Remediate)
    DiasAlertaCert      = 60
    NtpServers          = @("0.es.pool.ntp.org", "1.es.pool.ntp.org")
    SyslogTarget        = "udp://syslog.tudominio.local:514"
    ExcluirRedesRegex   = "IDS|IPS|Promiscuous|SPAN"

    # Notificaciones por Correo Electrónico
    EnviarCorreo        = $false
    SmtpServer          = "smtp.tudominio.local"
    SmtpPort            = 25
    MailFrom            = "vmware-toolkit@tudominio.local"
    MailTo              = @("admin-sistemas@tudominio.local")
}

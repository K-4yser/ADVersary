<div align="center">

<img src="Banner/ADVersary.jpg" alt="ADVersary Banner" style="border-radius: 15px; max-width: 100%;">

</div>

# 🛡️ ADVersary

<div align="center">

![PowerShell](https://img.shields.io/badge/PowerShell-5.1+-5391FE.svg?style=flat&logo=powershell&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Windows%20Server-0078D4.svg?style=flat&logo=windows&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-00C853.svg?style=flat)

**Herramienta de despliegue automatizado para crear entornos de Active Directory vulnerables con fines educativos y de pentesting**

</div>

---

## 📖 Descripción

<p align="justify">
Automatiza el despliegue de entornos Active Directory vulnerables con 16+ vectores de ataque. Ideal para práctica de pentesting, formación en seguridad ofensiva y desarrollo de habilidades en Red Team.
</p>

> [!WARNING]
> **⚠️ ENTORNO DE LABORATORIO ÚNICAMENTE**
> 
> Este proyecto implementa vulnerabilidades reales de Active Directory con fines educativos.
> **Nunca** ejecutar en entornos de producción o sistemas sin autorización explícita.

---

## 🎯 Vectores de Ataque Implementados

<div style="text-align: justify">

#### [+] Autenticación y Kerberos
- **Kerberoasting** - Extracción de hashes de cuentas de servicio
- **AS-REP Roasting** - Ataque a cuentas sin pre-autenticación Kerberos
- **Pass-the-Hash (PtH)** - Reutilización de hashes NTLM
- **Pass-the-Ticket (PtT)** - Inyección de tickets Kerberos
- **Golden Ticket** - Falsificación de TGT con hash KRBTGT
- **Silver Ticket** - Falsificación de TGS para servicios específicos

#### [+] Escalación de Privilegios
- **ACL/ACE Abuse** - Explotación de permisos mal configurados
- **DCSync Attack** - Replicación de credenciales del Domain Controller
- **DnsAdmins Privilege Escalation** - Escalación vía grupo DnsAdmins
- **Password Spraying** - Ataque de fuerza bruta con contraseñas comunes

#### [+] Configuraciones Inseguras
- **SMB Relay Attack** - Relay de autenticación SMB sin firma
- **LDAP Anonymous Bind** - Enumeración sin autenticación
- **Weak Password Policy** - Políticas de contraseñas débiles
- **Zerologon (CVE-2020-1472)** - Vulnerabilidad crítica de Netlogon

#### [+] Fuga de Información
- **Password in Description** - Contraseñas almacenadas en descripciones de usuario
- **Weak Service Credentials** - Credenciales débiles en cuentas de servicio
- **Default Credentials** - Contraseñas predeterminadas de la empresa

</div>

---

## ⚙️ Requisitos

<div style="text-align: justify">

- **Sistema Operativo:**
    - Windows Server 2016/2019 (recomendado)
    - Windows Server 2022 (compatible, pero NO vulnerable a Zerologon)
- **RAM:**
    - 4-8 GB
- **CPU:**
    - 2-4 cores
- **Disco:**
    - 60-100 GB
- **Red:**
    - Red aislada (NAT o Host-Only) **altamente recomendada**

</div>

---

## 🚀 Instalación

```powershell
# 1. Descargar
git clone https://github.com/K-4yser/ADVersary.git
cd ADVersary

# 2. Instalar AD
Set-ExecutionPolicy Bypass -Scope Process
.\ADVersary-Instalacion.ps1

# 3. Desplegar laboratorio vulnerable
Import-Module .\ADVersary-Despliegue.ps1
Invoke-RTAD -UsersLimit 100 -DomainName "lab.local"
```

---

## 🔄 Restauración

<p align="justify">
Es altamente recomendable crear un snapshot de la máquina virtual antes de ejecutar el despliegue. Esto permite restaurar el sistema a un estado limpio en caso de errores o para realizar múltiples pruebas.
</p>

**Crear Snapshot:**
- VMware: `VM → Snapshot → Take Snapshot`
- VirtualBox: `Machine → Take Snapshot`
- Hyper-V: `Actions → Checkpoint`
- Proxmox: `VM → Snapshot → Create`

**Desinstalar Active Directory (si no usas snapshot):**

```powershell
# Degradar el Domain Controller
Uninstall-ADDSDomainController -DemoteOperationMasterRole -Force

# Desinstalar el rol de AD DS
Uninstall-WindowsFeature AD-Domain-Services -Restart
```
> [!NOTE]
> La desinstalación completa puede tardar varios minutos y requiere reinicio.
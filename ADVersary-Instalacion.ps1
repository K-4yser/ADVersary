#Requires -Version 5.1
#Requires -RunAsAdministrator

# Función auxiliar para convertir máscara de subred a PrefixLength
function Get-PrefixLength {
    param([string]$SubnetMask)

    try {
        $ipAddr = [ipaddress]$SubnetMask
        $binaryString = [convert]::ToString($ipAddr.Address, 2)
        $paddedBinary = $binaryString.PadLeft(32, '0')
        $reversedBinary = -join ($paddedBinary.ToCharArray() | ForEach-Object { $_ })

        # Revertir el orden de bytes
        $bytes = $ipAddr.GetAddressBytes()
        [Array]::Reverse($bytes)
        $reversedIP = New-Object System.Net.IPAddress(,$bytes)
        $binaryStr = [convert]::ToString($reversedIP.Address, 2).PadLeft(32, '0')

        return ($binaryStr.ToCharArray() | Where-Object {$_ -eq '1'}).Count
    }
    catch {
        # Fallback: usar tabla de conversiones comunes
        switch ($SubnetMask) {
            "255.255.255.255" { return 32 }
            "255.255.255.254" { return 31 }
            "255.255.255.252" { return 30 }
            "255.255.255.248" { return 29 }
            "255.255.255.240" { return 28 }
            "255.255.255.224" { return 27 }
            "255.255.255.192" { return 26 }
            "255.255.255.128" { return 25 }
            "255.255.255.0"   { return 24 }
            "255.255.254.0"   { return 23 }
            "255.255.252.0"   { return 22 }
            "255.255.248.0"   { return 21 }
            "255.255.240.0"   { return 20 }
            "255.255.0.0"     { return 16 }
            "255.0.0.0"       { return 8 }
            default           {
                Write-Host "[!] Mascara de subred no reconocida: $SubnetMask" -ForegroundColor Red
                return 24  # Valor por defecto
            }
        }
    }
}

# Función para validar direcciones IP
function Test-ValidIP {
    param([string]$IP)

    if ([string]::IsNullOrWhiteSpace($IP)) {
        return $false
    }

    try {
        $null = [ipaddress]$IP
        return $true
    }
    catch {
        return $false
    }
}

# Banner
function Show-RTADBanner {
    Write-Host ''
    Write-Host '[By Jean Pierre Montalvo (aka K-4yser)]' -ForegroundColor Yellow

    $banner = @(
        '  ________   ________   ________   _________                        _________   _______    ________   ___  ___       '
        ' |\   __  \ |\   __  \ |\   __  \ |\___   ___\                     |\___   ___\|\  ___ \  |\   ____\ |\  \|\  \      '
        ' \ \  \|\  \\ \  \|\  \\ \  \|\  \\|___ \  \_|      __________      \|___ \  \_|\ \   __/| \ \  \___| \ \  \\\  \    '
        '  \ \   _  _\\ \  \\\  \\ \  \\\  \    \ \  \      |\__________\         \ \  \  \ \  \_|/__\ \  \     \ \   __  \   '
        '   \ \  \\  \|\ \  \\\  \\ \  \\\  \    \ \  \     \|__________|          \ \  \  \ \  \_|\ \\ \  \____ \ \  \ \  \  '
        '    \ \__\\ _\ \ \_______\\ \_______\    \ \__\                            \ \__\  \ \_______\\ \_______\\ \__\ \__\ '
        '     \|__|\|__| \|_______| \|_______|     \|__|                             \|__|   \|_______| \|_______| \|__|\|__| '
    )

    $banner | ForEach-Object { Write-Host $_ -ForegroundColor Cyan }
    Write-Host ''
    Write-Host '  [ Instalacion de Active Directory Domain Services ]' -ForegroundColor Yellow
    Write-Host ''
}

# Ocultar cursor
[Console]::CursorVisible = $false

Show-RTADBanner

# Obtener nombre actual del equipo
$currentName = $env:COMPUTERNAME

# Mostrar cursor
[Console]::CursorVisible = $true

# VALIDAR LAS FASES [1-2]

# FASE 1: Primera ejecución - Solicitar nombre del DC

if ($currentName -match '^WIN-[A-Z0-9]+$') {
    Write-Host ''
    Write-Host '[?] Ingresa el nombre para el Domain Controller' -ForegroundColor Cyan
    Write-Host '    Ejemplo: DC01, LAB-DC, DC-CONTOSO' -ForegroundColor Gray
    Write-Host '    Presiona Enter para usar: DC-RTAD' -ForegroundColor Gray
    Write-Host ''
    Write-Host '[>] Nombre del DC: ' -ForegroundColor Cyan -NoNewline
    $inputName = Read-Host

    if ([string]::IsNullOrWhiteSpace($inputName)) {
        $ComputerName = "DC-RTAD"
    } else {
        $ComputerName = $inputName.Trim()
    }

    Write-Host ''
    Write-Host '[X] Nombre seleccionado:' $ComputerName -ForegroundColor Green
    Write-Host ''

    # Ocultar cursor
    [Console]::CursorVisible = $false
}

# FASE 2: Segunda ejecución - Ya tiene nombre personalizado, solicitar dominio

else {
    $ComputerName = $currentName
    Write-Host ''
    Write-Host '[#] Nombre del DC:' $ComputerName -ForegroundColor Green
    Write-Host ''

    # Solicitar nombre del dominio (SOLO en segunda ejecución)
    Write-Host '[?] Ingresa el nombre del dominio (FQDN)' -ForegroundColor Cyan
    Write-Host '    Ejemplo: contoso.com, lab.local, miempresa.net' -ForegroundColor Gray
    Write-Host '    Formato: nombre.extension (ej: contoso.com)' -ForegroundColor Gray
    Write-Host ''
    Write-Host '[>] Nombre del dominio: ' -ForegroundColor Cyan -NoNewline
    $inputDomain = Read-Host

    # Validar que no esté vacío
    while ([string]::IsNullOrWhiteSpace($inputDomain)) {
        Write-Host ''
        Write-Host '[!] El nombre del dominio no puede estar vacio' -ForegroundColor Red
        Write-Host '[>] Nombre del dominio: ' -ForegroundColor Cyan -NoNewline
        $inputDomain = Read-Host
    }

    $DomainName = $inputDomain.Trim()

    # Validar formato del dominio y advertir sobre caracteres problemáticos
    if ($DomainName -match '[^a-zA-Z0-9\.\-]') {
        Write-Host ''
        Write-Host '[!] ADVERTENCIA: El dominio contiene caracteres especiales' -ForegroundColor Yellow
        Write-Host '    Algunos caracteres pueden causar problemas en Active Directory' -ForegroundColor Yellow
        Write-Host ''
    }

    # Advertir si el dominio contiene guiones (puede funcionar pero es menos común)
    if ($DomainName -match '-') {
        Write-Host ''
        Write-Host '[!] NOTA: El dominio contiene guiones (-)' -ForegroundColor Yellow
        Write-Host '    Esto es valido pero menos comun. Ejemplos recomendados:' -ForegroundColor Gray
        Write-Host '    - contoso.com' -ForegroundColor Gray
        Write-Host '    - lab.local' -ForegroundColor Gray
        Write-Host '    - roottech.net (sin guiones)' -ForegroundColor Gray
        Write-Host ''
        Write-Host '[?] Continuar con' $DomainName '? (S/N): ' -ForegroundColor Cyan -NoNewline
        $confirm = Read-Host

        if ($confirm -ne 'S' -and $confirm -ne 's') {
            Write-Host ''
            Write-Host '[!] Operacion cancelada. Ejecuta el script nuevamente.' -ForegroundColor Yellow
            Write-Host ''
            [Console]::CursorVisible = $true
            exit 0
        }
        Write-Host ''
    }

    # Generar NetBiosName automáticamente (primera parte del dominio en mayúsculas, sin guiones)
    $NetBiosName = (($DomainName.Split('.')[0]) -replace '-','').ToUpper()

    Write-Host '[#] Dominio seleccionado:' $DomainName -ForegroundColor Green
    Write-Host '[#] Nombre NetBIOS:' $NetBiosName -ForegroundColor Green
    Write-Host ''

    # Ocultar cursor
    [Console]::CursorVisible = $false
}

if ($currentName -ne $ComputerName) {
    Write-Host ''
    Write-Host '[*] Configuracion de red estatica para el Domain Controller' -ForegroundColor Yellow
    Write-Host ''
    
    # Mostrar cursor
    [Console]::CursorVisible = $true
    
    # Solicitar configuración de red
    Write-Host '[?] Deseas configurar una IP estatica? (S/N): ' -ForegroundColor Cyan -NoNewline
    $configureIP = Read-Host
    
    if ($configureIP -eq 'S' -or $configureIP -eq 's') {
        Write-Host ''

        # Validar IP Address
        do {
            Write-Host '[>] Ingresa la direccion IP: ' -ForegroundColor Cyan -NoNewline
            $ipAddress = Read-Host
            if (-not (Test-ValidIP $ipAddress)) {
                Write-Host '[!] Direccion IP invalida. Intenta nuevamente.' -ForegroundColor Red
            }
        } while (-not (Test-ValidIP $ipAddress))

        # Validar Subnet Mask
        do {
            Write-Host '[>] Ingresa la mascara de subred (ejemplo: 255.255.255.0): ' -ForegroundColor Cyan -NoNewline
            $subnetMask = Read-Host
            if (-not (Test-ValidIP $subnetMask)) {
                Write-Host '[!] Mascara de subred invalida. Intenta nuevamente.' -ForegroundColor Red
            }
        } while (-not (Test-ValidIP $subnetMask))

        # Validar Gateway
        do {
            Write-Host '[>] Ingresa la puerta de enlace: ' -ForegroundColor Cyan -NoNewline
            $gateway = Read-Host
            if (-not (Test-ValidIP $gateway)) {
                Write-Host '[!] Puerta de enlace invalida. Intenta nuevamente.' -ForegroundColor Red
            }
        } while (-not (Test-ValidIP $gateway))

        # Validar DNS (opcional)
        Write-Host '[>] Ingresa el servidor DNS (ejemplo: 8.8.8.8 o dejar vacio para usar esta misma IP): ' -ForegroundColor Cyan -NoNewline
        $dnsServer = Read-Host

        if ([string]::IsNullOrWhiteSpace($dnsServer)) {
            $dnsServer = $ipAddress
        }
        elseif (-not (Test-ValidIP $dnsServer)) {
            Write-Host '[!] DNS invalido, usando IP del servidor como DNS: ' $ipAddress -ForegroundColor Yellow
            $dnsServer = $ipAddress
        }
        
        Write-Host ''
        Write-Host '[*] Aplicando configuracion de red estatica...' -ForegroundColor Yellow
        
        try {
            # Obtener el adaptador de red activo
            $adapter = Get-NetAdapter | Where-Object {$_.Status -eq "Up"} | Select-Object -First 1
            
            if ($adapter) {
                # Remover configuración DHCP
                Remove-NetIPAddress -InterfaceAlias $adapter.Name -Confirm:$false -ErrorAction SilentlyContinue
                Remove-NetRoute -InterfaceAlias $adapter.Name -Confirm:$false -ErrorAction SilentlyContinue
                
                # Configurar IP estática
                $prefixLength = Get-PrefixLength -SubnetMask $subnetMask
                New-NetIPAddress -InterfaceAlias $adapter.Name -IPAddress $ipAddress -PrefixLength $prefixLength -DefaultGateway $gateway -ErrorAction Stop | Out-Null
                
                # Configurar DNS
                Set-DnsClientServerAddress -InterfaceAlias $adapter.Name -ServerAddresses $dnsServer -ErrorAction Stop
                
                Write-Host '[#] Configuracion de red aplicada correctamente' -ForegroundColor Green
                Write-Host '    IP:      ' $ipAddress -ForegroundColor White
                Write-Host '    Mascara: ' $subnetMask -ForegroundColor White
                Write-Host '    Gateway: ' $gateway -ForegroundColor White
                Write-Host '    DNS:     ' $dnsServer -ForegroundColor White
                Write-Host ''
            } else {
                Write-Host '[!] No se encontro un adaptador de red activo' -ForegroundColor Red
                Write-Host ''
            }
        } catch {
            Write-Host '[!] Error configurando red:' $_.Exception.Message -ForegroundColor Red
            Write-Host '[!] Continuando sin configuracion estatica...' -ForegroundColor Yellow
            Write-Host ''
        }
    } else {
        Write-Host ''
        Write-Host '[!] Omitiendo configuracion de IP estatica' -ForegroundColor Yellow
        Write-Host ''
    }
    
    # Ocultar cursor
    [Console]::CursorVisible = $false
}

# Verificar y cambiar nombre del equipo
if ($currentName -ne $ComputerName) {
    Write-Host ''
    Write-Host '[*] Cambiando el nombre de equipo a' $ComputerName -ForegroundColor Yellow
    Write-Host ''

    try {
        Rename-Computer -NewName $ComputerName -Force -ErrorAction Stop
        Write-Host ''
        Write-Host '[#] Nombre de equipo cambiado exitosamente' -ForegroundColor Green
        Write-Host ''
        Write-Host ''
        Write-Host '================================================' -ForegroundColor Cyan
        Write-Host '[!] REINICIO NECESARIO - FASE 1/2' -ForegroundColor Yellow
        Write-Host '================================================' -ForegroundColor Cyan
        Write-Host ''
        Write-Host '[!] El equipo debe reiniciarse para aplicar el cambio de nombre' -ForegroundColor Yellow
        Write-Host ''
        Write-Host '[*] SIGUIENTE PASO:' -ForegroundColor Cyan
        Write-Host '    1. Tras el reinicio, inicia sesion como Administrador' -ForegroundColor White
        Write-Host '    2. Ejecuta este script nuevamente: .\ADVersary-Instalacion.ps1' -ForegroundColor White
        Write-Host '    3. El script te pedira el nombre del dominio (ej: contoso.com)' -ForegroundColor White
        Write-Host ''
        Write-Host '[*] Reiniciando en 20 segundos...' -ForegroundColor Yellow
        Write-Host ''
        
        # Mostrar cursor
        [Console]::CursorVisible = $true
        
        Sleep 20
        Restart-Computer -Force
        exit
    } catch {
        Write-Host ''
        Write-Host '[!] Error al cambiar nombre del equipo:' $_.Exception.Message -ForegroundColor Red
        Write-Host ''
        [Console]::CursorVisible = $true
        exit 1
    }
} else {
    Write-Host ''
    Write-Host '[#] Nombre de equipo ya configurado:' $currentName -ForegroundColor Green
    Write-Host ''
}

# Instalar servicios de dominio

Write-Host ''
Write-Host '[*] Instalando los servicios de dominio y configurando el dominio' -ForegroundColor Yellow
Write-Host ''

try {
    # Instalar RSAT-ADDS
    Write-Host '[*] Instalando RSAT-ADDS...' -ForegroundColor Cyan
    Add-WindowsFeature RSAT-ADDS -ErrorAction Stop | Out-Null

    # Instalar AD-Domain-Services
    Write-Host '[*] Instalando AD-Domain-Services...' -ForegroundColor Cyan
    Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools -ErrorAction Stop | Out-Null

    # Verificar que los roles se instalaron correctamente
    Write-Host '[*] Verificando instalacion de roles...' -ForegroundColor Cyan
    $installedRoles = Get-WindowsFeature | Where-Object {$_.Installed -and ($_.Name -eq 'AD-Domain-Services' -or $_.Name -eq 'RSAT-ADDS')}

    if ($installedRoles.Count -lt 2) {
        throw "No se instalaron todos los roles necesarios. Instalados: $($installedRoles.Count)/2"
    }

    Write-Host ''
    Write-Host '[#] Roles instalados y verificados correctamente' -ForegroundColor Green
    Write-Host ''
} catch {
    Write-Host ''
    Write-Host '[!] Error al instalar roles:' $_.Exception.Message -ForegroundColor Red
    Write-Host ''
    [Console]::CursorVisible = $true
    exit 1
}

# Importar módulos necesarios
Write-Host '[*] Importando modulos necesarios...' -ForegroundColor Cyan
try {
    Import-Module ServerManager -ErrorAction Stop
    Import-Module ADDSDeployment -ErrorAction Stop
    Write-Host '[#] Modulos importados correctamente' -ForegroundColor Green
    Write-Host ''
} catch {
    Write-Host '[!] Error al importar modulos:' $_.Exception.Message -ForegroundColor Red
    Write-Host ''
    exit 1
}

# Configurar el dominio
Write-Host ''
Write-Host '[*] Configurando el dominio' $DomainName -ForegroundColor Yellow
Write-Host '[!] Se solicitara la contrasena de administrador del dominio' -ForegroundColor Yellow
Write-Host '    Esta contrasena se usara para el modo de restauracion de servicios (DSRM)' -ForegroundColor Gray
Write-Host ''

# Mostrar cursor
[Console]::CursorVisible = $true

# Solicitar contraseña de SafeMode (DSRM)
$SafeModePassword = Read-Host -AsSecureString -Prompt "[>] Ingresa la contrasena de SafeMode (DSRM)"

# Validar que no esté vacía
$BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SafeModePassword)
$PlainPassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
[System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)

while ([string]::IsNullOrWhiteSpace($PlainPassword)) {
    Write-Host ''
    Write-Host '[!] La contrasena no puede estar vacia' -ForegroundColor Red
    $SafeModePassword = Read-Host -AsSecureString -Prompt "[>] Ingresa la contrasena de SafeMode (DSRM)"
    
    $BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SafeModePassword)
    $PlainPassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)
}

# Limpiar variable de contraseña en texto plano
$PlainPassword = $null

Write-Host ''
Write-Host '[*] Iniciando configuracion del dominio...' -ForegroundColor Yellow
Write-Host ''

# Ocultar cursor
[Console]::CursorVisible = $false

try {
    Install-ADDSForest `
        -CreateDnsDelegation:$false `
        -DatabasePath "C:\Windows\NTDS" `
        -DomainMode "WinThreshold" `
        -DomainName $DomainName `
        -DomainNetbiosName $NetBiosName `
        -ForestMode "WinThreshold" `
        -InstallDns:$true `
        -LogPath "C:\Windows\NTDS" `
        -NoRebootOnCompletion:$false `
        -SysvolPath "C:\Windows\SYSVOL" `
        -SafeModeAdministratorPassword $SafeModePassword `
        -Force:$true
        
    Write-Host ''
    Write-Host '[#] Dominio configurado correctamente' -ForegroundColor Green
    Write-Host ''
} catch {
    Write-Host ''
    Write-Host '[!] Error al configurar el dominio:' $_.Exception.Message -ForegroundColor Red
    Write-Host ''
    [Console]::CursorVisible = $true
    exit 1
}

Write-Host ''
Write-Host '================================================' -ForegroundColor Cyan
Write-Host '[!] INSTALACION COMPLETADA - FASE 2/2' -ForegroundColor Green
Write-Host '================================================' -ForegroundColor Cyan
Write-Host ''
Write-Host '[!] El equipo se reiniciara automaticamente' -ForegroundColor Red
Write-Host '[!] Tras el reinicio, inicia sesion como:' -ForegroundColor Yellow
Write-Host '    Usuario: Administrador' -ForegroundColor White
Write-Host '    Dominio:' $DomainName -ForegroundColor White
Write-Host ''
Write-Host '[*] Siguiente paso: Ejecutar ADVersary-Despliegue.ps1' -ForegroundColor Cyan
Write-Host '    Comando:' -ForegroundColor Gray
Write-Host '    Set-ExecutionPolicy -ExecutionPolicy Bypass' -ForegroundColor White
Write-Host '    Import-Module .\ADVersary-Despliegue.ps1' -ForegroundColor White
Write-Host '    Invoke-RTAD -UsersLimit 100 -DomainName "' -NoNewline -ForegroundColor White
Write-Host $DomainName -NoNewline -ForegroundColor Yellow
Write-Host '"' -ForegroundColor White
Write-Host ''

# Mostrar cursor
[Console]::CursorVisible = $true


#Requires -Version 5.1
#Requires -Modules ActiveDirectory

#Variables Globales

$Global:Spacing = "`t"
$Global:PlusLine = "$($Global:Spacing)[+]"
$Global:ErrorLine = "$($Global:Spacing)[#]"
$Global:TabINF = "$($Global:Spacing)`t[*]"

# Detección automática del idioma del sistema para compatibilidad universal
# Detecta el nombre correcto del grupo Domain Admins según el idioma de Windows Server

$Global:DomainAdminsGroup = try {
    # Método 1: Intentar obtener el grupo por SID del dominio (más confiable)
    $domainSID = (Get-ADDomain).DomainSID.Value
    $group = Get-ADGroup -Filter "SID -eq '$domainSID-512'" -ErrorAction Stop
    Write-Verbose "Grupo Domain Admins detectado por SID: $($group.Name)"
    $group.Name
} catch {
    # Método 2: Detectar por idioma del sistema operativo
    try {
        $osLanguage = (Get-WmiObject Win32_OperatingSystem).OSLanguage
        # 1033 = English
        # 3082 = Spanish (España)
        # 2058 = Spanish (México)
        if ($osLanguage -eq 3082 -or $osLanguage -eq 2058) {
            Write-Verbose "Sistema operativo en espanol detectado (codigo: $osLanguage)"
            "Admins. del dominio"
        } else {
            Write-Verbose "Sistema operativo en ingles detectado (codigo: $osLanguage)"
            "Domain Admins"
        }
    } catch {
        # Método 3: Fallback final por cultura del usuario
        if ((Get-Culture).Name -like "es-*") {
            Write-Verbose "Fallback: Cultura en espanol detectada"
            "Admins. del dominio"
        } else {
            Write-Verbose "Fallback: Cultura en ingles detectada"
            "Domain Admins"
        }
    }
}

# Configuración de logging
$Global:LogFile = if ($PSCommandPath) {
    Join-Path -Path (Split-Path -Parent $PSCommandPath) -ChildPath 'eventos.log'
} else {
    Join-Path -Path (Get-Location).Path -ChildPath 'eventos.log'
}

# Listas de usuarios
$Global:UsersAD = @('Aaren', 'Aarika', 'Abagael', 'Abagail', 'Abbe', 'Abbey', 'Abbi', 'Abbie', 'Abby', 'Abbye', 'Abigael', 'Abigail', 'Abigale', 'Abra', 'Ada', 'Adah', 'Adaline', 'Adan', 'Adara', 'Adda', 'Addi', 'Addia', 'Addie', 'Addy', 'Adel', 'Adela', 'Adelaida', 'Adelaide', 'Adele', 'Adelheid', 'Adelice', 'Adelina', 'Adelind', 'Adeline', 'Adella', 'Adelle', 'Adena', 'Adey', 'Adi', 'Adiana', 'Adina', 'Adora', 'Adore', 'Adoree', 'Adorne', 'Adrea', 'Adria', 'Adriaens', 'Adrian', 'Adriana', 'Adriane', 'Adrianna', 'Adrianne', 'Adriena', 'Adrienne', 'Aeriel', 'Aeriela', 'Aeriell', 'Afton', 'Ag', 'Agace', 'Agata', 'Agatha', 'Agathe', 'Aggi', 'Aggie', 'Aggy', 'Agna', 'Agnella', 'Agnes', 'Agnese', 'Agnesse', 'Agneta', 'Agnola', 'Agretha', 'Aida', 'Aidan', 'Aigneis', 'Aila', 'Aile', 'Ailee', 'Aileen', 'Ailene', 'Ailey', 'Aili', 'Ailina', 'Ailis', 'Ailsun', 'Ailyn', 'Aime', 'Aimee', 'Aimil', 'Aindrea', 'Ainslee', 'Ainsley', 'Ainslie', 'Ajay', 'Alaine', 'Alameda', 'Alana', 'Alanah', 'Alane', 'Alanna', 'Alayne', 'Alberta', 'Albertina', 'Albertine', 'Albina', 'Alecia', 'Aleda', 'Aleece', 'Aleen', 'Alejandra', 'Alejandrina', 'Alena', 'Alene', 'Alessandra', 'Aleta', 'Alethea', 'Alex', 'Alexa', 'Alexandra', 'Alexandrina', 'Alexi', 'Alexia', 'Alexina', 'Alexine', 'Alexis', 'Alfi', 'Alfie', 'Alfreda', 'Alfy', 'Ali', 'Alia', 'Alica', 'Alice', 'Alicea', 'Alicia', 'Alida', 'Alidia', 'Alie', 'Alika', 'Alikee', 'Alina', 'Aline', 'Alis', 'Alisa', 'Alisha', 'Alison', 'Alissa', 'Alisun', 'Alix', 'Aliza', 'Alla', 'Alleen', 'Allegra', 'Allene', 'Alli', 'Allianora', 'Allie', 'Allina', 'Allis', 'Allison', 'Allissa', 'Allix', 'Allsun', 'Allx', 'Ally', 'Allyce', 'Allyn', 'Allys', 'Allyson')

$Global:PassBad = @('123123', 'baseball', 'abc123', 'football', 'monkey', 'letmein', '696969', 'shadow', 'master', '666666', 'qwertyuiop', '123321', 'mustang', '1234567890', 'michael', '654321', 'superman', '1qaz2wsx', '7777777', 'fuckyou', '121212', '000000', 'qazwsx', '123qwe', 'killer', 'trustno1', 'jordan', 'jennifer', 'zxcvbnm', 'asdfgh', 'hunter', 'buster', 'soccer', 'harley', 'batman', 'andrew', 'tigger', 'sunshine', 'iloveyou')

$Global:Groups = @('Office Admin','IT Admins','Executives','Senior management','Project management','IT Helpdesk','Marketing','Sales','Accounting')
$Global:HighGroups = @('Office Admin','IT Admins','Executives')
$Global:MidGroups = @('Senior management','Project management','IT Helpdesk')
$Global:NormalGroups = @('Marketing','Sales','Accounting')

# Arrays para tracking de usuarios por grupo
$Global:OfficeAdmin = @()
$Global:ITAdmins = @()
$Global:Executives = @()
$Global:Seniormanagement = @()
$Global:Projectmanagement = @()
$Global:ITHelpdesk = @()
$Global:Marketing = @()
$Global:Sales = @()
$Global:Accounting = @()

# Configuración de permisos
$Global:ACLperm = @('GenericAll','GenericWrite','WriteOwner','WriteDACL','Self')

# Servicios y SPNs
$Global:ServicesAccountsAndSPNs = @('mssql_svc,mssqlserver','http_svc,httpserver','exchange_svc,exserver')

# Tracking de usuarios
$Global:InitialAccessUsers = @()
$Global:CreatedUsers = @()
$Global:RemainingUsers = @()
$Global:ACLUser = ""
$Global:AllObjects = @()
$Global:Domain = ""

# Mapeo de grupos a códigos numéricos
$Global:GroupOrder = @('Marketing','Sales','Accounting','Senior management','Project management','IT Helpdesk','Office Admin','IT Admins','Executives')
$Global:GroupIndex = @{}
for ($i = 0; $i -lt $Global:GroupOrder.Count; $i++) {
    $Global:GroupIndex[$Global:GroupOrder[$i]] = ($i + 1).ToString()
}

# Funciones de Mensajes

function Initialize-LogFile {
    if (-not (Test-Path $Global:LogFile)) {
        try {
            New-Item -Path $Global:LogFile -ItemType File -Force | Out-Null
        }
        catch {
            Write-Warning "No se pudo crear el archivo de log en: $Global:LogFile"
        }
    }
}

function Write-LogLine {
    param(
        [string]$Text,
        [string]$Prefix = '',
        [string]$Color = 'Gray',
        [switch]$AddLeadingBreak,
        [switch]$IncludeTimestamp
    )

    $line = if ($Prefix) { "$Prefix $Text" } else { $Text }

    if ($AddLeadingBreak) { Write-Host '' }
    Write-Host $line.Trim() -ForegroundColor $Color

    if (-not [string]::IsNullOrWhiteSpace($Text)) {
        try {
            $logLine = if ($IncludeTimestamp) {
                "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Text
            } else {
                $Text
            }
            Add-Content -Path $Global:LogFile -Value $logLine -Encoding UTF8 -ErrorAction SilentlyContinue
        }
        catch {
        }
    }
}

function Write-Good { 
    param([string]$String) 
    Write-LogLine -Text $String -Prefix $Global:PlusLine -Color 'Green' -AddLeadingBreak 
    Write-Host ''
}

function Write-Bad { 
    param([string]$String) 
    Write-LogLine -Text $String -Prefix $Global:ErrorLine -Color 'Red' 
}

function Write-Info { 
    param([string]$String) 
    Write-LogLine -Text $String -Prefix $Global:TabINF -Color 'Gray' 
}

function Write-Section { 
    param([string]$Text, [string]$Color = 'Cyan') 
    Write-LogLine -Text "[-] $Text" -Color $Color -AddLeadingBreak 
}

function Write-Alert {
    param([string]$Text)
    Write-LogLine -Text "[!] $Text" -Color 'Yellow'
}

function Write-ErrorDetails {
    param(
        [string]$Context,
        [System.Management.Automation.ErrorRecord]$ErrorRecord
    )

    $errorMsg = @"
ERROR en $Context
    Mensaje: $($ErrorRecord.Exception.Message)
    Tipo: $($ErrorRecord.Exception.GetType().FullName)
    Linea: $($ErrorRecord.InvocationInfo.ScriptLineNumber)
    Script: $($ErrorRecord.InvocationInfo.ScriptName)
"@

    Write-Bad $errorMsg
    Write-LogLine -Text $errorMsg -IncludeTimestamp
}

# Funciones de Utilidad

function Show-RTADBanner {
    # Ocultar cursor para mejor presentación visual
    [Console]::CursorVisible = $false
    
    Write-Host ''
    Write-Host '[By Jean Pierre Montalvo (aka K-4yser)]' -ForegroundColor Yellow

    $banner = @(
		'  ________   ________   ________   _________                        _________   _______    ________   ___  ___       '
		' |\   __  \ |\   __  \ |\   __  \ |\___   ___\                     |\___   ___\|\  ___ \  |\   ____\ |\  \|\  \      '
		' \ \  \|\  \\ \  \|\  \\ \  \|\  \\|___ \  \_|      __________      \|___ \  \_|\ \   __/| \ \  \___| \ \  \\\  \    '
		'  \ \   _  _\\ \  \\\  \\ \  \\\  \    \ \  \      |\__________|         \ \  \  \ \  \_|/__\ \  \     \ \   __  \   '
		'   \ \  \\  |\ \  \\\  \\ \  \\\  \    \ \  \     \|__________|          \ \  \  \ \  \_|\ \\ \  \____ \ \  \ \  \  '
		'    \ \__\\ _\ \ \_______\\ \_______\    \ \__\                            \ \__\  \ \_______\\ \_______\\ \__\ \__\ '
		'     \|__|\|__| \|_______| \|_______|     \|__|                             \|__|   \|_______| \|_______| \|__|\|__| '
    )

    $banner | ForEach-Object { Write-Host $_ -ForegroundColor Cyan }
    Write-Host ''
    Write-Host '  [ Configuracion de Laboratorio Vulnerable de Active Directory ]' -ForegroundColor Yellow
    Write-Host ''
}

function Get-RandomItem {
    param([array]$InputList)
    
    if ($InputList.Count -eq 0) {
        return $null
    }
    return Get-Random -InputObject $InputList
}

function Get-GroupCode {
    param([string]$Name)
    
    if ($Global:GroupIndex.ContainsKey($Name)) {
        return $Global:GroupIndex[$Name]
    }
    return $null
}

function Get-GroupNameFromCode {
    param([string]$Code)
    
    if (-not $Code) { return $null }
    
    [int]$codeInt = 0
    if (-not [int]::TryParse($Code, [ref]$codeInt)) {
        return $null
    }
    
    $index = $codeInt - 1
    if ($index -lt 0 -or $index -ge $Global:GroupOrder.Count) {
        return $null
    }
    
    return $Global:GroupOrder[$index]
}

function Get-GroupMembers {
    param([string]$GroupName)
    
    switch ($GroupName) {
        'Office Admin'       { return $Global:OfficeAdmin }
        'IT Admins'          { return $Global:ITAdmins }
        'Executives'         { return $Global:Executives }
        'Senior management'  { return $Global:Seniormanagement }
        'Project management' { return $Global:Projectmanagement }
        'IT Helpdesk'        { return $Global:ITHelpdesk }
        'Marketing'          { return $Global:Marketing }
        'Sales'              { return $Global:Sales }
        'Accounting'         { return $Global:Accounting }
        default              { return @() }
    }
}

function Get-GroupMembersByCode {
    param([string]$Code)
    
    $groupName = Get-GroupNameFromCode $Code
    if ($groupName) {
        return Get-GroupMembers -GroupName $groupName
    }
    return @()
}

# Funciones de Active Directory

function Add-RTADUser {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$false)]
        [int]$Limit = 1
    )
    
    Add-Type -AssemblyName System.Web -ErrorAction SilentlyContinue
    
    $createdCount = 0
    $attempts = 0
    $maxAttempts = [Math]::Max($Limit * 3, $Limit + 10)
    
    while ($createdCount -lt $Limit -and $attempts -lt $maxAttempts) {
        $attempts++

        $firstname = Get-RandomItem -InputList $Global:UsersAD
        $lastname = Get-RandomItem -InputList $Global:UsersAD
        $SamAccountName = ("{0}.{1}" -f $firstname, $lastname).ToLower()

        # Verificar si el usuario ya existe
        if ($Global:CreatedUsers -contains $SamAccountName) {
            continue
        }

        if (Get-ADUser -Filter "SamAccountName -eq '$SamAccountName'" -ErrorAction SilentlyContinue) {
            continue
        }

        $principalname = "{0}.{1}" -f $firstname, $lastname
        $generated_password = [System.Web.Security.Membership]::GeneratePassword(7,2)

        try {
            $userParams = @{
                Name = "$firstname $lastname"
                GivenName = $firstname
                Surname = $lastname
                SamAccountName = $SamAccountName
                UserPrincipalName = "$principalname@$Global:Domain"
                AccountPassword = (ConvertTo-SecureString $generated_password -AsPlainText -Force)
                PassThru = $true
                ErrorAction = 'Stop'
            }

            New-ADUser @userParams | Enable-ADAccount | Out-Null

            Write-Info "Usuario creado: $SamAccountName"
            $Global:CreatedUsers += $SamAccountName
            $Global:RemainingUsers += $SamAccountName
            $createdCount++
        }
        catch {
            Write-ErrorDetails -Context "Creación de usuario $SamAccountName" -ErrorRecord $_
            continue
        }
    }
    
    if ($createdCount -lt $Limit) {
        Write-Alert "Solo se crearon $createdCount de $Limit usuarios (intentos: $attempts)"
    }
}

function Add-RTADGroup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [array]$GroupList
    )
    
    if ($Global:CreatedUsers.Count -eq 0) {
        Write-Bad "No hay usuarios creados. Ejecuta Add-RTADUser primero."
        return
    }
    
    $noOfGroup = [Math]::Floor($Global:CreatedUsers.Length / 30)
    $Users = $Global:CreatedUsers.Length - 30 * $noOfGroup
    
    foreach ($group in $GroupList) {
        # Verificar si el grupo ya existe
        $existingGroup = Get-ADGroup -Filter "Name -eq '$group'" -ErrorAction SilentlyContinue
        
        if ($existingGroup) {
            Write-Info "Grupo ya existe: $group (omitiendo creacion)"
        }
        else {
            Write-Info "Creando grupo: $group"

            try {
                New-ADGroup -Name $group -GroupScope Global -ErrorAction Stop | Out-Null

                # Verificar que se creó correctamente
                $verifyGroup = Get-ADGroup -Identity $group -ErrorAction Stop
                Write-Info "  -> Grupo '$group' creado exitosamente"
            }
            catch {
                Write-ErrorDetails -Context "Creación de grupo '$group'" -ErrorRecord $_
                Write-Bad "CRITICO: No se pudo crear el grupo '$group' - El script puede fallar mas adelante"
                continue
            }
        }

        # Calcular número de usuarios según el tipo de grupo
        $noOfUsers = 0
        if (@(Compare-Object $GroupList $Global:HighGroups -SyncWindow 0).Length -eq 0) {
            $noOfUsers = $noOfGroup * 2
        }
        elseif (@(Compare-Object $GroupList $Global:MidGroups -SyncWindow 0).Length -eq 0) {
            if ($Users -ge 15) {
                $noOfUsers = [Math]::Floor(($Global:CreatedUsers.Length - (($noOfGroup + 1) * 15) - ($noOfGroup * 6)) / 3)
            }
            else {
                $noOfUsers = $noOfGroup * 3
            }
        }
        elseif (@(Compare-Object $GroupList $Global:NormalGroups -SyncWindow 0).Length -eq 0) {
            if ($Users -lt 30 -and $Users -gt 15) {
                $noOfUsers = [Math]::Floor(($noOfGroup + 1) * 15 / 3)
            }
            elseif ($Users -le 15 -and $Users -ne 0) {
                $noOfUsers = [Math]::Floor(($noOfGroup * 15 + $Users) / 3)
            }
            else {
                $noOfUsers = $noOfGroup * 5
            }
        }
        
        # Agregar usuarios al grupo
        for ($i = 1; $i -le $noOfUsers; $i++) {
            if ($Global:RemainingUsers.Count -eq 0) {
                break
            }
            
            $randomuser = Get-RandomItem -InputList $Global:RemainingUsers
            
            Write-Info "Agregando usuario: $randomuser -> $group"
            
            try {
                Add-ADGroupMember -Identity $group -Members $randomuser -ErrorAction Stop
            }
            catch {
                Write-Warning "Error agregando usuario '$randomuser' al grupo '$group': $($_.Exception.Message)"
            }
            
            # Actualizar arrays globales
            switch ($group) {
                "Office Admin"       { $Global:OfficeAdmin += $randomuser }
                "IT Admins"          { $Global:ITAdmins += $randomuser }
                "Executives"         { $Global:Executives += $randomuser }
                "Senior management"  { $Global:Seniormanagement += $randomuser }
                "Project management" { $Global:Projectmanagement += $randomuser }
                "IT Helpdesk"        { $Global:ITHelpdesk += $randomuser }
                "Marketing"          { $Global:Marketing += $randomuser }
                "Sales"              { $Global:Sales += $randomuser }
                "Accounting"         { $Global:Accounting += $randomuser }
            }
            
            $Global:RemainingUsers = $Global:RemainingUsers | Where-Object { $_ -ne $randomuser }
        }
        
        $Global:AllObjects += $group
    }
    
    # Agregar IT Admins a Domain Admins (detectado automáticamente según idioma del sistema)
    try {
        Add-ADGroupMember -Identity $Global:DomainAdminsGroup -Members "IT Admins" -ErrorAction Stop
        Write-Info "IT Admins agregado a $Global:DomainAdminsGroup"
    }
    catch {
        Write-Warning "Error agregando 'IT Admins' a '${Global:DomainAdminsGroup}': $($_.Exception.Message)"
    }
}

function Add-RTADACL {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidateNotNullOrEmpty()]
        [string]$Destination,

        [Parameter(Mandatory=$true)]
        [ValidateNotNullOrEmpty()]
        [System.Security.Principal.IdentityReference]$Source,

        [Parameter(Mandatory=$true)]
        [ValidateNotNullOrEmpty()]
        [string]$Rights
    )
    
    try {
        $ADObject = [ADSI]("LDAP://$Destination")
        $identity = $Source
        $adRights = [System.DirectoryServices.ActiveDirectoryRights]$Rights
        $type = [System.Security.AccessControl.AccessControlType]::Allow
        $inheritanceType = [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        
        $ACE = New-Object System.DirectoryServices.ActiveDirectoryAccessRule $identity, $adRights, $type, $inheritanceType
        
        $ADObject.psbase.ObjectSecurity.AddAccessRule($ACE)
        $ADObject.psbase.CommitChanges()
    }
    catch {
        Write-Warning "Error aplicando ACL en '$Destination': $($_.Exception.Message)"
    }
}

function Add-RTADAcls {
    [CmdletBinding()]
    param()
    
    Write-Info "Configurando ACLs indebidas entre grupos..."
    
    # ACLs de grupos normales a grupos medios
    foreach ($abuse in $Global:ACLperm) {
        try {
            $ngroup = Get-RandomItem -InputList $Global:MidGroups
            $mgroup = Get-RandomItem -InputList $Global:NormalGroups
            $SrcGroup = Get-ADGroup -Identity $mgroup -ErrorAction Stop
            $DstGroup = Get-ADGroup -Identity $ngroup -ErrorAction Stop
            
            Add-RTADACL -Source $SrcGroup.SID -Destination $DstGroup.DistinguishedName -Rights $abuse
            Write-Info "ACL: $mgroup tiene $abuse sobre $ngroup"
        }
        catch {
            Write-Warning "Error configurando ACL ($abuse): $($_.Exception.Message)"
        }
    }
    
    # ACLs de grupos altos a grupos medios
    foreach ($abuse in $Global:ACLperm) {
        try {
            $hgroup = Get-RandomItem -InputList $Global:HighGroups
            $mgroup = Get-RandomItem -InputList $Global:MidGroups
            $SrcGroup = Get-ADGroup -Identity $hgroup -ErrorAction Stop
            $DstGroup = Get-ADGroup -Identity $mgroup -ErrorAction Stop
            
            Add-RTADACL -Source $SrcGroup.SID -Destination $DstGroup.DistinguishedName -Rights $abuse
            Write-Info "ACL: $hgroup tiene $abuse sobre $mgroup"
        }
        catch {
            Write-Warning "Error configurando ACL ($abuse): $($_.Exception.Message)"
        }
    }
    
    # ACLs de grupos altos a grupos normales
    foreach ($abuse in $Global:ACLperm) {
        try {
            $hgroup = Get-RandomItem -InputList $Global:HighGroups
            $ngroup = Get-RandomItem -InputList $Global:NormalGroups
            $SrcGroup = Get-ADGroup -Identity $hgroup -ErrorAction Stop
            $DstGroup = Get-ADGroup -Identity $ngroup -ErrorAction Stop
            
            Add-RTADACL -Source $SrcGroup.SID -Destination $DstGroup.DistinguishedName -Rights $abuse
            Write-Info "ACL: $hgroup tiene $abuse sobre $ngroup"
        }
        catch {
            Write-Warning "Error configurando ACL ($abuse): $($_.Exception.Message)"
        }
    }
}

function Enable-RTADKerberoasting {
    [CmdletBinding()]
    param()
    
    Add-Type -AssemblyName System.Web -ErrorAction SilentlyContinue
    
    foreach ($sv in $Global:ServicesAccountsAndSPNs) {
        $svc = $sv.Split(',')[0]
        $spn = $sv.Split(',')[1]
        
        # Alternar entre contraseña débil y aleatoria
        if (Get-Random -Maximum 2) {
            $password = Get-RandomItem -InputList $Global:PassBad
        }
        else {
            $password = [System.Web.Security.Membership]::GeneratePassword(7,2)
        }
        
        try {
            $userParams = @{
                Name = $svc
                SamAccountName = $svc
                ServicePrincipalNames = "$svc/$spn.$Global:Domain"
                AccountPassword = (ConvertTo-SecureString $password -AsPlainText -Force)
                PassThru = $true
                ErrorAction = 'Stop'
            }
            
            New-ADUser @userParams | Enable-ADAccount | Out-Null
            
            $randomgroup = Get-RandomItem -InputList $Global:MidGroups
            Add-ADGroupMember -Identity $randomgroup -Members $svc -ErrorAction Stop
            
            Write-Info "Cuenta de servicio creada: $svc -> $randomgroup"
        }
        catch {
            Write-Warning "Error creando cuenta de servicio '$svc': $($_.Exception.Message)"
        }
    }
}

function Enable-RTADASREPRoasting {
    [CmdletBinding()]
    param()
    
    $pool = @($Global:Marketing + $Global:Sales + $Global:Accounting | Sort-Object -Unique)
    $iterations = [Math]::Min($pool.Count, (Get-Random -Minimum 1 -Maximum 6))
    
    for ($i = 1; $i -le $iterations; $i++) {
        if ($pool.Count -eq 0) { break }
        
        $randomuser = Get-RandomItem -InputList $pool
        $pool = $pool | Where-Object { $_ -ne $randomuser }
        $password = Get-RandomItem -InputList $Global:PassBad
        
        try {
            Set-ADAccountPassword -Identity $randomuser -Reset -NewPassword (ConvertTo-SecureString $password -AsPlainText -Force) -ErrorAction Stop
            Set-ADAccountControl -Identity $randomuser -DoesNotRequirePreAuth $true -ErrorAction Stop
            
            Write-Info "AS-REP Roasting habilitado: $randomuser"
            $Global:InitialAccessUsers += $randomuser
        }
        catch {
            Write-Warning "Error configurando AS-REP Roasting para '$randomuser': $($_.Exception.Message)"
        }
    }
}

function Add-RTADDnsAdmins {
    [CmdletBinding()]
    param()
    
    try {
        Set-ADGroup -Identity "DnsAdmins" -GroupScope Universal -ErrorAction Stop
        Set-ADGroup -Identity "DnsAdmins" -GroupScope Global -ErrorAction Stop
    }
    catch {
        Write-Warning "Error ajustando grupo DnsAdmins: $($_.Exception.Message)"
    }
    
    Add-Type -AssemblyName System.Web -ErrorAction SilentlyContinue
    
    $firstname = Get-RandomItem -InputList $Global:UsersAD
    $lastname = Get-RandomItem -InputList $Global:UsersAD
    $SamAccountName = ("{0}.{1}" -f $firstname, $lastname).ToLower()
    $principalname = "{0}.{1}" -f $firstname, $lastname
    $password = "UberSecurePassword"
    
    try {
        $userParams = @{
            Name = "$firstname $lastname"
            GivenName = $firstname
            Surname = $lastname
            SamAccountName = $SamAccountName
            UserPrincipalName = "$principalname@$Global:Domain"
            AccountPassword = (ConvertTo-SecureString $password -AsPlainText -Force)
            PassThru = $true
            ErrorAction = 'Stop'
        }
        
        New-ADUser @userParams | Enable-ADAccount | Out-Null
        
        Add-ADGroupMember -Identity "DnsAdmins" -Members $SamAccountName -ErrorAction Stop
        Set-ADUser $SamAccountName -Description "DNS Admin" -ErrorAction Stop
        
        Write-Info "DnsAdmins: Usuario agregado -> $SamAccountName"
    }
    catch {
        Write-Warning "Error configurando DnsAdmins: $($_.Exception.Message)"
    }
}

function Set-RTADDefaultPassword {
    [CmdletBinding()]
    param()
    
    Add-Type -AssemblyName System.Web -ErrorAction SilentlyContinue
    
    $pool = @($Global:Marketing + $Global:Sales + $Global:Accounting | Sort-Object -Unique)
    $iterations = [Math]::Min($pool.Count, (Get-Random -Minimum 1 -Maximum 6))
    
    for ($i = 1; $i -le $iterations; $i++) {
        if ($pool.Count -eq 0) { break }
        
        $randomuser = Get-RandomItem -InputList $pool
        $pool = $pool | Where-Object { $_ -ne $randomuser }
        $password = [System.Web.Security.Membership]::GeneratePassword(7,2)
        
        try {
            Set-ADAccountPassword -Identity $randomuser -Reset -NewPassword (ConvertTo-SecureString $password -AsPlainText -Force) -ErrorAction Stop
            Set-ADUser $randomuser -Description "Contraseña creada para el usuario: $password" -ChangePasswordAtLogon $true -ErrorAction Stop
            
            Write-Info "Contrasena en descripcion: $randomuser ($password)"
            $Global:InitialAccessUsers += $randomuser
        }
        catch {
            Write-Warning "Error estableciendo contrasena por defecto para '$randomuser': $($_.Exception.Message)"
        }
    }
}

function Enable-RTADPasswordSpraying {
    [CmdletBinding()]
    param()
    
    $same_password = ($Global:Domain -replace "\..*$", "") + ([string](Get-Random -Maximum 100)).PadLeft(3, '0')
    
    $pool = @($Global:Marketing + $Global:Sales + $Global:Accounting | Sort-Object -Unique)
    $iterations = [Math]::Min($pool.Count, (Get-Random -Minimum 2 -Maximum 6))
    
    for ($i = 1; $i -le $iterations; $i++) {
        if ($pool.Count -eq 0) { break }
        
        $randomuser = Get-RandomItem -InputList $pool
        $pool = $pool | Where-Object { $_ -ne $randomuser }
        
        try {
            Set-ADAccountPassword -Identity $randomuser -Reset -NewPassword (ConvertTo-SecureString $same_password -AsPlainText -Force) -ErrorAction Stop
            Set-ADUser $randomuser -Description "Contraseña predefinida de la empresa (cambiar cuanto antes)" -ChangePasswordAtLogon $true -ErrorAction Stop
            
            Write-Info "Password Spraying: $randomuser (password: $same_password)"
            $Global:InitialAccessUsers += $randomuser
        }
        catch {
            Write-Warning "Error aplicando password spraying a '$randomuser': $($_.Exception.Message)"
        }
    }
}

function Enable-RTADDCSync {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [string]$Group
    )
    
    try {
        $Identity = Get-ADGroup -Identity $Group -ErrorAction Stop
        $RootDSE = [ADSI]"LDAP://RootDSE"
        $DefaultNamingContext = $RootDSE.defaultNamingContext
        $ConfigurationNamingContext = $RootDSE.configurationNamingContext
        $UserPrincipal = New-Object Security.Principal.NTAccount("$Identity")
        
        DSACLS "$DefaultNamingContext" /G "$($UserPrincipal):CA;Replicating Directory Changes" | Out-Null
        DSACLS "$ConfigurationNamingContext" /G "$($UserPrincipal):CA;Replicating Directory Changes" | Out-Null
        
        DSACLS "$DefaultNamingContext" /G "$($UserPrincipal):CA;Replicating Directory Changes All" | Out-Null
        DSACLS "$ConfigurationNamingContext" /G "$($UserPrincipal):CA;Replicating Directory Changes All" | Out-Null
        
        DSACLS "$DefaultNamingContext" /G "$($UserPrincipal):CA;Replicating Directory Changes In Filtered Set" | Out-Null
        DSACLS "$ConfigurationNamingContext" /G "$($UserPrincipal):CA;Replicating Directory Changes In Filtered Set" | Out-Null
        
        Write-Info "DCSync habilitado para: $Group"
    }
    catch {
        Write-Warning "Error configurando DCSync para '$Group': $($_.Exception.Message)"
    }
}

# Funciones de Hardening Inverso

function Disable-RTADSMBSigning {
    [CmdletBinding()]
    param()
    
    try {
        Set-SmbClientConfiguration -RequireSecuritySignature 0 -EnableSecuritySignature 0 -Confirm:$false -Force -ErrorAction Stop
        Write-Info "SMB Signing deshabilitado"
    }
    catch {
        Write-Warning "Error deshabilitando SMB Signing: $($_.Exception.Message)"
    }
}

function Enable-RTADWinRM {
    [CmdletBinding()]
    param()
    
    try {
        Enable-PSRemoting -Force -ErrorAction Stop
        Set-Item wsman:\localhost\client\trustedhosts * -Force -ErrorAction Stop
        Set-PSSessionConfiguration -Name "Microsoft.PowerShell" -SecurityDescriptorSddl "O:NSG:BAD:P(A;;GA;;;BA)(A;;GA;;;WD)(A;;GA;;;IU)S:P(AU;FA;GA;;;WD)(AU;SA;GXGW;;;WD)" -Force -ErrorAction Stop
        
        Write-Info "WinRM habilitado"
    }
    catch {
        Write-Warning "Error habilitando WinRM: $($_.Exception.Message)"
    }
}

function Enable-RTADAnonymousLDAP {
    [CmdletBinding()]
    param()
    
    try {
        $Dcname = Get-ADDomain | Select-Object -ExpandProperty DistinguishedName
        $Adsi = 'LDAP://CN=Directory Service,CN=Windows NT,CN=Services,CN=Configuration,' + $Dcname
        $AnonADSI = [ADSI]$Adsi
        $AnonADSI.Put("dSHeuristics", "0000002")
        $AnonADSI.SetInfo()
        
        $ADSI = [ADSI]('LDAP://CN=Users,' + $Dcname)
        $Anon = New-Object System.Security.Principal.NTAccount("ANONYMOUS LOGON")
        $SID = $Anon.Translate([System.Security.Principal.SecurityIdentifier])
        $adRights = [System.DirectoryServices.ActiveDirectoryRights]"GenericRead"
        $type = [System.Security.AccessControl.AccessControlType]"Allow"
        $inheritanceType = [System.DirectoryServices.ActiveDirectorySecurityInheritance]"All"
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule $SID, $adRights, $type, $inheritanceType
        $ADSI.PSBase.ObjectSecurity.ModifyAccessRule([System.Security.AccessControl.AccessControlModification]::Add, $ace, [ref]$false)
        $ADSI.PSBase.CommitChanges()
        
        Write-Info "LDAP anonimo habilitado"
    }
    catch {
        Write-Warning "Error habilitando LDAP anonimo: $($_.Exception.Message)"
    }
}

function Add-RTADPublicSMBShare {
    [CmdletBinding()]
    param()
    
    $sharePath = 'C:\Common'
    
    if (-not (Test-Path $sharePath)) {
        New-Item -Path $sharePath -ItemType Directory | Out-Null
    }
    
    $dnsPassword = 'UberSecurePassword'
    $dnsRestartScript = @"
`$dnsPassword = ConvertTo-SecureString '$dnsPassword' -AsPlainText -Force
`$credential = New-Object System.Management.Automation.PSCredential ('administrator', `$dnsPassword)
Invoke-Command -ComputerName . -Credential `$credential -ScriptBlock { Restart-Service -Name 'DNS Server' }
"@
    
    Set-Content -Path "$sharePath\DNSrestart.ps1" -Value $dnsRestartScript -Encoding UTF8
    
    # SID de Everyone
    $everyoneSid = New-Object System.Security.Principal.SecurityIdentifier([System.Security.Principal.WellKnownSidType]::WorldSid, $null)
    $everyoneName = $everyoneSid.Translate([System.Security.Principal.NTAccount]).Value
    
    try {
        New-SmbShare -Name Common -Path $sharePath -FullAccess $everyoneName -ErrorAction Stop | Out-Null
        Write-Info "Recurso compartido SMB creado: \\$env:COMPUTERNAME\Common"
    }
    catch {
        Write-Warning "Error creando recurso compartido SMB: $($_.Exception.Message)"
    }
    
    # Habilitar cuenta Guest (Invitado)
    $guestUser = Get-LocalUser -Name 'Guest' -ErrorAction SilentlyContinue
    if (-not $guestUser) {
        $guestUser = Get-LocalUser -Name 'Invitado' -ErrorAction SilentlyContinue
    }
    
    if ($guestUser -and -not $guestUser.Enabled) {
        try {
            Enable-LocalUser -Name $guestUser.Name -ErrorAction Stop
            Write-Info "Cuenta Guest habilitada"
        }
        catch {
            Write-Warning "Error habilitando cuenta Guest: $($_.Exception.Message)"
        }
    }
    
    # ACL de sistema de archivos
    try {
        $acl = Get-Acl $sharePath
        $AccessRule = New-Object System.Security.AccessControl.FileSystemAccessRule($everyoneSid, "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow")
        $acl.SetAccessRule($AccessRule)
        $acl | Set-Acl $sharePath
        
        Set-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name 'EveryoneIncludesAnonymous' -Value '1' -ErrorAction Stop
        New-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' -Name "NullSessionShares" -PropertyType MultiString -Value $sharePath -Force -ErrorAction Stop | Out-Null
        
        Write-Info "ACL y configuracion de NullSession aplicadas"
    }
    catch {
        Write-Warning "Error configurando ACL o NullSession: $($_.Exception.Message)"
    }
}

function Disable-RTADFirewall {
    [CmdletBinding()]
    param()
    
    try {
        netsh advfirewall set allprofiles state off | Out-Null
        Write-Info "Firewall deshabilitado"
    }
    catch {
        Write-Warning "Error deshabilitando Firewall: $($_.Exception.Message)"
    }
}

function Remove-RTADDefender {
    [CmdletBinding()]
    param()
    
    Write-Info "Intentando desinstalar Windows Defender..."
    
    try {
        Uninstall-WindowsFeature -Name Windows-Defender -ErrorAction Stop | Out-Null
        Write-Good "Windows Defender desinstalado (requiere reinicio)"
    }
    catch {
        Write-Warning "Error desinstalando Windows Defender: $($_.Exception.Message)"
    }
}

function Test-RTADZerologon {
    [CmdletBinding()]
    param()
    
    Write-Info "Verificando vulnerabilidad Zerologon (CVE-2020-1472)..."
    
    try {
        # Obtener información del sistema operativo
        $os = Get-WmiObject -Class Win32_OperatingSystem
        $osVersion = [System.Version]$os.Version
        $buildNumber = $os.BuildNumber
        
        # Obtener hotfixes instalados
        $hotfixes = Get-HotFix -ErrorAction SilentlyContinue
        
        # KB que parchean Zerologon
        $zerologonPatches = @(
            'KB4571694',  # Windows Server 2008 R2
            'KB4571723',  # Windows Server 2012
            'KB4571736',  # Windows Server 2012 R2
            'KB4571756',  # Windows Server 2016
            'KB4571702',  # Windows Server 2019
            'KB4577051',  # Windows Server 2019 (actualización)
            'KB4577069'   # Windows Server 2016 (actualización)
        )
        
        # Verificar si algún parche está instalado
        $patchInstalled = $false
        foreach ($patch in $zerologonPatches) {
            if ($hotfixes | Where-Object { $_.HotFixID -eq $patch }) {
                $patchInstalled = $true
                Write-Info "Parche Zerologon detectado: $patch"
                break
            }
        }
        
        # Determinar vulnerabilidad basada en versión y parches
        $isVulnerable = $false
        $vulnerabilityReason = ""
        
        # Windows Server 2022 (Build 20348+) - NO vulnerable (lanzado después del parche)
        if ([int]$buildNumber -ge 20348) {
            $isVulnerable = $false
            Write-Info "Windows Server 2022 detectado - NO vulnerable (incluye correcciones de fabrica)"
            Write-Info "Build: $buildNumber | Version: $($os.Caption)"
        }
        # Windows Server 2019 (Build 17763)
        elseif ($buildNumber -eq 17763 -and -not $patchInstalled) {
            $isVulnerable = $true
            $vulnerabilityReason = "Windows Server 2019 sin parches de seguridad de agosto 2020"
        }
        # Windows Server 2016 (Build 14393)
        elseif ($buildNumber -eq 14393 -and -not $patchInstalled) {
            $isVulnerable = $true
            $vulnerabilityReason = "Windows Server 2016 sin parches de seguridad de agosto 2020"
        }
        # Windows Server 2012 R2 (Build 9600)
        elseif ($buildNumber -eq 9600 -and -not $patchInstalled) {
            $isVulnerable = $true
            $vulnerabilityReason = "Windows Server 2012 R2 sin parches de seguridad de agosto 2020"
        }
        # Windows Server 2012 (Build 9200)
        elseif ($buildNumber -eq 9200 -and -not $patchInstalled) {
            $isVulnerable = $true
            $vulnerabilityReason = "Windows Server 2012 sin parches de seguridad de agosto 2020"
        }
        # Windows Server 2008 R2 (Build 7601)
        elseif ($buildNumber -eq 7601 -and -not $patchInstalled) {
            $isVulnerable = $true
            $vulnerabilityReason = "Windows Server 2008 R2 sin parches de seguridad de agosto 2020"
        }
        
        # Registrar resultado
        if ($isVulnerable) {
            Write-Good "Sistema POTENCIALMENTE VULNERABLE a Zerologon (CVE-2020-1472)"
            Write-Info "Razon: $vulnerabilityReason"
            Write-Info "Build: $buildNumber | Version: $($os.Caption)"
            Write-Alert "NOTA: Para laboratorios, se recomienda Windows Server 2016/2019 sin parches"
        }
        elseif ([int]$buildNumber -lt 20348) {
            Write-Info "Sistema NO vulnerable a Zerologon (parches instalados)"
            Write-Info "Build: $buildNumber | Version: $($os.Caption)"
        }
        
        return $isVulnerable
    }
    catch {
        Write-Warning "Error verificando Zerologon: $($_.Exception.Message)"
        return $false
    }
}

# Función de Verificación

# Verifica que los componentes del laboratorio se hayan creado correctamente
function Test-RTADDeployment {
    Write-Host ''
    Write-Host '================================================' -ForegroundColor Cyan
    Write-Section "Verificacion del laboratorio"
    Write-Host '================================================' -ForegroundColor Cyan
    $errors = 0
    
    # Verificar usuarios creados
      # Obtener todos los usuarios excepto cuentas del sistema
    $allUsers = Get-ADUser -Filter * -Properties Created
    $systemAccounts = @('Administrator', 'Guest', 'krbtgt', 'KRBTGT')

    # Filtrar usuarios creados por el script (excluyendo cuentas del sistema)
    $createdUsers = $allUsers | Where-Object {
        $_.Name -notin $systemAccounts -and
        $_.SamAccountName -notin $systemAccounts
    }

    $userCount = $createdUsers.Count
    if ($userCount -gt 0) {
        Write-Info "Usuarios creados: $userCount"
    } else {
        Write-Bad "No se encontraron usuarios creados"
        $errors++
    }
    
    # Verificar grupos
    $groups = @('Office Admin','IT Admins','Executives','Senior management','Project management','IT Helpdesk','Marketing','Sales','Accounting')
    foreach ($group in $groups) {
        try {
            Get-ADGroup -Identity $group -ErrorAction Stop | Out-Null
            Write-Info "Grupo verificado: $group"
        } catch {
            Write-Bad "Grupo NO encontrado: $group"
            $errors++
        }
    }
    
    # Verificar cuentas de servicio
    $services = @('mssql_svc', 'http_svc', 'exchange_svc')
    foreach ($svc in $services) {
        try {
            Get-ADUser -Identity $svc -ErrorAction Stop | Out-Null
            Write-Info "Cuenta de servicio verificada: $svc"
        } catch {
            Write-Bad "Cuenta de servicio NO encontrada: $svc"
            $errors++
        }
    }
    
    # Verificar recurso compartido
    try {
        Get-SmbShare -Name "Common" -ErrorAction Stop | Out-Null
        Write-Info "Recurso compartido SMB verificado: Common"
    } catch {
        Write-Bad "Recurso compartido SMB NO encontrado: Common"
        $errors++
    }
    
    # Verificar política de contraseñas
    $policy = Get-ADDefaultDomainPasswordPolicy
    if ($policy.MinPasswordLength -eq 4 -and $policy.ComplexityEnabled -eq $false) {
        Write-Info "Politica de contrasenas debil aplicada correctamente"
    } else {
        Write-Bad "Politica de contrasenas NO aplicada correctamente"
        $errors++
    }
    
    # Resumen final
    Write-Host ""
    Write-Host '================================================' -ForegroundColor Cyan
    if ($errors -eq 0) {
        Write-Host '[!] VERIFICACION COMPLETADA - TODO OK' -ForegroundColor Green
        Write-Host '================================================' -ForegroundColor Cyan
        return $true
    } else {
        Write-Host '[!] VERIFICACION COMPLETADA CON' $errors 'ERRORES' -ForegroundColor Yellow
        Write-Host '================================================' -ForegroundColor Cyan
        return $false
    }
}

function Invoke-RTAD {
    
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$false)]
        [int]$UsersLimit = 100,
        
        [Parameter(Mandatory=$true)]
        [ValidateNotNullOrEmpty()]
        [string]$DomainName
    )
    
    # Inicializar archivo de log
    Initialize-LogFile
    
    # Tracking de tiempo
    $startTime = Get-Date
    
    # Mostrar banner
    Show-RTADBanner
    
    # Validar que el dominio proporcionado coincida con el dominio actual
    try {
        $currentDomain = Get-ADDomain -ErrorAction Stop
        $currentDomainFQDN = $currentDomain.DNSRoot

        if ($DomainName -ne $currentDomainFQDN) {
            Write-Host ''
            Write-Host '[!] ERROR: El dominio proporcionado no coincide con el dominio actual' -ForegroundColor Red
            Write-Host '    Dominio proporcionado: ' -NoNewline -ForegroundColor Yellow
            Write-Host $DomainName -ForegroundColor White
            Write-Host '    Dominio actual (AD):   ' -NoNewline -ForegroundColor Yellow
            Write-Host $currentDomainFQDN -ForegroundColor White
            Write-Host ''
            Write-Host '[*] Por favor ejecuta el script con el dominio correcto:' -ForegroundColor Cyan
            Write-Host '    Invoke-RTAD -UsersLimit' $UsersLimit '-DomainName "' -NoNewline -ForegroundColor White
            Write-Host $currentDomainFQDN -NoNewline -ForegroundColor Yellow
            Write-Host '"' -ForegroundColor White
            Write-Host ''
            throw "Dominio incorrecto: se esperaba '$currentDomainFQDN' pero se proporcionó '$DomainName'"
        }
    }
    catch {
        Write-Host ''
        Write-Host '[!] ERROR: No se pudo obtener informacion del dominio' -ForegroundColor Red
        Write-Host '    ' $_.Exception.Message -ForegroundColor Yellow
        Write-Host ''
        Write-Host '[*] Asegurate de:' -ForegroundColor Cyan
        Write-Host '    1. Estar ejecutando en un Domain Controller' -ForegroundColor White
        Write-Host '    2. Tener permisos de Domain Admin' -ForegroundColor White
        Write-Host '    3. Que Active Directory este instalado y funcionando' -ForegroundColor White
        Write-Host ''
        throw
    }

    # Configurar dominio global
    $Global:Domain = $DomainName

    Write-Alert ("Archivo de log: {0}" -f $Global:LogFile)
    Write-Alert ("Inicio del despliegue: {0}" -f $startTime.ToString("yyyy-MM-dd HH:mm:ss"))
    Write-Info "Dominio actual (AD): $currentDomainFQDN"
    Write-Info "Dominio objetivo: $Global:Domain"
    
    # Verificar si el script ya se ejecutó antes
    $existingGroups = @()
    foreach ($group in $Global:HighGroups + $Global:MidGroups + $Global:NormalGroups) {
        if (Get-ADGroup -Filter "Name -eq '$group'" -ErrorAction SilentlyContinue) {
            $existingGroups += $group
        }
    }
    
    if ($existingGroups.Count -gt 0) {
        Write-Host ''
        Write-Host '================================================' -ForegroundColor Yellow
        Write-Host '[!] ADVERTENCIA: Configuracion existente detectada' -ForegroundColor Yellow
        Write-Host '================================================' -ForegroundColor Yellow
        Write-Alert "Se detectaron $($existingGroups.Count) grupos del laboratorio ya creados"
        Write-Alert "El script omitira la creacion de elementos existentes"
        Write-Info "Grupos detectados: $($existingGroups -join ', ')"
        Write-Host ''
        Write-Host '[?] ¿Deseas continuar? (S/N): ' -NoNewline -ForegroundColor Cyan
        $response = Read-Host
        if ($response -notmatch '^[Ss]$') {
            Write-Host ''
            Write-Alert "Despliegue cancelado por el usuario"
            return
        }
        Write-Host ''
    }
    
    # Configurar política de contraseñas débiles
    Write-Section "Configurando politica de contrasenas"
    
    $domain = Get-ADDomain
    try {
        Set-ADDefaultDomainPasswordPolicy `
            -Identity $domain `
            -LockoutDuration 00:01:00 `
            -LockoutObservationWindow 00:01:00 `
            -ComplexityEnabled $false `
            -ReversibleEncryptionEnabled $false `
            -MinPasswordLength 4 `
            -ErrorAction Stop
        
        Write-Good "Politica de contrasenas debiles aplicada"
        
    } catch {
        Write-Alert "Error configurando politica de contrasenas: $($_.Exception.Message)"
    }
    
    # Creación de usuarios
    Write-Section "Creacion de usuarios"
    Add-RTADUser -Limit $UsersLimit
    Write-Good "Usuarios creados: $($Global:CreatedUsers.Count)"
    
    # Creación de grupos
    Write-Section "Creacion de grupos"
    Add-RTADGroup -GroupList $Global:HighGroups
    Write-Good "Grupos de alto privilegio creados"
    
    Add-RTADGroup -GroupList $Global:MidGroups
    Write-Good "Grupos de privilegio medio creados"
    
    Add-RTADGroup -GroupList $Global:NormalGroups
    Write-Good "Grupos estandar creados"
    
    # ACL iniciales
    Write-Section "Configuracion de ACLs iniciales"
    Add-RTADAcls
    Write-Good "ACLs indebidas configuradas"
    
    # Servicios y cuentas especiales
    Write-Section "Servicios y cuentas especiales"
    Enable-RTADKerberoasting
    Write-Good "Kerberoasting configurado"
    
    Enable-RTADASREPRoasting
    Write-Good "AS-REP Roasting configurado"
    
    Add-RTADDnsAdmins
    Write-Good "DnsAdmins configurado"
    
    # Contraseñas débiles
    Write-Section "Configuracion de contrasenas debiles"
    Set-RTADDefaultPassword
    Write-Good "Contrasenas en descripcion configuradas"
    
    Enable-RTADPasswordSpraying
    Write-Good "Password Spraying configurado"
    
    # DCSync
    Write-Section "Configuracion de DCSync"
    $privilegedGroup = Get-RandomItem -InputList $Global:HighGroups
    Enable-RTADDCSync -Group $privilegedGroup
    Write-Good "DCSync configurado para: $privilegedGroup"
    
    # Hardening inverso
    Write-Section "Hardening inverso (debilitamiento de seguridad)"
    Disable-RTADSMBSigning
    Write-Good "SMB Signing deshabilitado"
    
    Enable-RTADWinRM
    Write-Good "WinRM habilitado"
    
    Enable-RTADAnonymousLDAP
    Write-Good "LDAP anonimo habilitado"
    
    Add-RTADPublicSMBShare
    Write-Good "Recurso compartido publico creado"
    
    Remove-RTADDefender
    
    Disable-RTADFirewall
    Write-Good "Firewall deshabilitado"
    
    # Verificar Zerologon
    Write-Section "Verificacion de Zerologon"
    Test-RTADZerologon
    Write-Good "Verificacion de Zerologon completada"
    
    # Verificación final
    $verificationPassed = Test-RTADDeployment
    
    # Resumen final del despliegue
    $endTime = Get-Date
    $duration = $endTime - $startTime
    
    Write-Host ''
    Write-Host '================================================' -ForegroundColor Cyan
    Write-Section "Resumen del despliegue"
    Write-Host '================================================' -ForegroundColor Cyan
    Write-Info "Tiempo total: $($duration.Minutes) minutos $($duration.Seconds) segundos"
    Write-Info "Usuarios totales creados: $($Global:CreatedUsers.Count)"
    Write-Info "Usuarios con acceso inicial: $($Global:InitialAccessUsers.Count)"
    
    if ($verificationPassed) {
        Write-Host ''
        Write-Host '[!] LABORATORIO CONFIGURADO EXITOSAMENTE' -ForegroundColor Green
    } else {
        Write-Host ''
        Write-Host '[!] Laboratorio configurado con advertencias' -ForegroundColor Yellow
        Write-Host '[!] Revisar archivo de log para mas detalles' -ForegroundColor Yellow
    }
    Write-Host '================================================' -ForegroundColor Cyan
    
    Write-Section "Fin del despliegue"
    Write-Alert "Reinicio en 10 segundos..."
    
    # Mostrar cursor nuevamente
    [Console]::CursorVisible = $true
    
    Sleep 10
    Restart-Computer -Force
}
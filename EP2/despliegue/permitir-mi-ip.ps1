<#
  Permite la IP pública de este equipo en los grupos de seguridad de las 4 EC2, para poder entrar por SSH, a Kafbat UI y al panel
  de RabbitMQ desde otra red (por ejemplo, la sala donde se presenta). La aplicación en sí no lo necesita: es pública.

  Abre solo lo necesario (puertos de administración, nunca los de los servicios):
      cleanfresh-sg-bff     22
      cleanfresh-sg-ms      22
      cleanfresh-sg-mq      22, 15672, 15673   (SSH y panel de RabbitMQ)
      cleanfresh-sg-kafka   22, 8090           (SSH y Kafbat UI)

  Uso (PowerShell, con credenciales vigentes del laboratorio):
      .\EP2\despliegue\permitir-mi-ip.ps1                       # detecta la IP sola
      .\EP2\despliegue\permitir-mi-ip.ps1 -Ip 200.1.2.3         # una IP concreta
      .\EP2\despliegue\permitir-mi-ip.ps1 -Quitar 190.5.59.49   # además, retira una IP anterior
  Se puede repetir: si la regla ya existe, la ignora.
#>
param(
  [string]$Ip,
  [string]$Quitar
)
$aws = (Get-Command aws -ErrorAction SilentlyContinue).Source
if (-not $aws) { $aws = "$env:LOCALAPPDATA\Programs\Amazon\AWSCLIV2\aws.exe" }

if (-not $Ip) { $Ip = (Invoke-RestMethod https://checkip.amazonaws.com).Trim() }
if ($Ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { throw "La IP '$Ip' no es válida" }
Write-Host "IP a permitir: $Ip"

$reglas = [ordered]@{
  "cleanfresh-sg-bff"   = @(22)
  "cleanfresh-sg-ms"    = @(22)
  "cleanfresh-sg-mq"    = @(22, 15672, 15673)
  "cleanfresh-sg-kafka" = @(22, 8090)
}

function Grupo($nombre) {
  $salida = & $aws ec2 describe-security-groups --filters "Name=group-name,Values=$nombre" --query "SecurityGroups[0].GroupId" --output text 2>&1
  if ($LASTEXITCODE -ne 0) { throw "No se pudo consultar el grupo ${nombre}: $($salida | Out-String)" }
  $id = ($salida | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] } | Out-String).Trim()
  if (-not $id -or $id -eq "None") { throw "No existe el grupo $nombre" }
  $id
}

foreach ($nombre in $reglas.Keys) {
  $sg = Grupo $nombre
  foreach ($puerto in $reglas[$nombre]) {
    $permiso = "IpProtocol=tcp,FromPort=$puerto,ToPort=$puerto,IpRanges=[{CidrIp=$Ip/32}]"
    $salida = & $aws ec2 authorize-security-group-ingress --group-id $sg --ip-permissions $permiso 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Host ("  + {0,-20} {1,6}  abierto" -f $nombre, $puerto) }
    elseif (($salida | Out-String) -match "Duplicate") { Write-Host ("  = {0,-20} {1,6}  ya estaba" -f $nombre, $puerto) }
    else { Write-Host ("  ! {0,-20} {1,6}  {2}" -f $nombre, $puerto, ($salida | Out-String).Trim()) -ForegroundColor Red }
    if ($Quitar) {
      & $aws ec2 revoke-security-group-ingress --group-id $sg --ip-permissions "IpProtocol=tcp,FromPort=$puerto,ToPort=$puerto,IpRanges=[{CidrIp=$Quitar/32}]" 2>&1 | Out-Null
    }
  }
}
if ($Quitar) { Write-Host "IP retirada (si estaba): $Quitar" }
Write-Host "Listo. Prueba: Test-NetConnection 3.220.33.167 -Port 8090"

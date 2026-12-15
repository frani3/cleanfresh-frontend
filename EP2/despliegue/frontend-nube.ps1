<#
  Publica el frontend en AWS (Spec 049) y lo deja detrás de la misma API Gateway que ya sirve la API.

  Por qué así: la cuenta de AWS Academy no tiene CloudFront y S3 solo sirve HTTP, que Cognito rechaza como URL de retorno.
  La API Gateway ya tiene HTTPS, así que reparte por ruta:
      ANY /api/{proxy+}   -> BFF :8080   (con el JWT Authorizer de Cognito)
      OPTIONS /api/{proxy+} -> BFF :8080 (sin authorizer: el preflight no manda token)
      GET /  y  GET /{proxy+} -> nginx :80 en la EC2 del BFF (la aplicación; pública, sin authorizer)

  Qué hace, en orden (se puede repetir):
    1. npm run build   (con el .env de la raíz: las REACT_APP_* quedan dentro del paquete)
    2. abre el puerto 80 en el grupo de seguridad del BFF
    3. copia el build a la EC2 del BFF y levanta nginx en Docker (cualquier ruta devuelve index.html)
    4. crea las integraciones y rutas nuevas en la API Gateway y quita las rutas viejas
    5. agrega la URL de la API Gateway como callback y logout del App Client de Cognito (localhost:3000 se mantiene)

  Requisitos: AWS CLI con credenciales vigentes del laboratorio, la llave labsuser.pem, Node y tar.
  Uso (PowerShell, desde la raíz del repo del frontend):
      .\EP2\despliegue\frontend-nube.ps1 -Llave "$env:USERPROFILE\Downloads\labsuser.pem"
#>
param(
  [string]$Llave = "$env:USERPROFILE\Downloads\labsuser.pem",
  [string]$IpBff = "54.234.252.2",
  [string]$Region = "us-east-1",
  [switch]$SinBuild
)
$ErrorActionPreference = "Continue"
$aws = (Get-Command aws -ErrorAction SilentlyContinue).Source
if (-not $aws) { $aws = "$env:LOCALAPPDATA\Programs\Amazon\AWSCLIV2\aws.exe" }
function Aws {
  # PowerShell 5.1 convierte en error cualquier línea de la salida de errores del CLI (incluso un aviso): se decide por el código de salida.
  $salida = & $aws @args 2>&1
  if ($LASTEXITCODE -ne 0) { throw "aws $($args -join ' ') falló: $($salida | Out-String)" }
  $salida | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }
}

$raiz = (Resolve-Path "$PSScriptRoot\..\..").Path

# --- 1. build ---
if (-not $SinBuild) {
  Write-Host "1) npm run build"
  Push-Location $raiz; try { $env:CI = "true"; npm run build; if ($LASTEXITCODE -ne 0) { throw "npm run build falló" } } finally { Pop-Location }
}
if (-not (Test-Path "$raiz\build\index.html")) { throw "No existe build\index.html" }

# --- datos de la cuenta ---
$api = Aws apigatewayv2 get-apis --query "Items[?Name=='cleanfresh-api']|[0].ApiId" --output text
$url = Aws apigatewayv2 get-api --api-id $api --query ApiEndpoint --output text
$sgBff = Aws ec2 describe-security-groups --filters "Name=group-name,Values=cleanfresh-sg-bff" --query "SecurityGroups[0].GroupId" --output text
$pool = Aws cognito-idp list-user-pools --max-results 20 --query "UserPools[?Name=='cleanfresh-users']|[0].Id" --output text
$client = Aws cognito-idp list-user-pool-clients --user-pool-id $pool --query "UserPoolClients[?ClientName=='cleanfresh-spa']|[0].ClientId" --output text
Write-Host "API $api  ($url)"

# --- 2. puerto 80 ---
Write-Host "2) puerto 80 del grupo de seguridad del BFF"
try {
  & $aws ec2 authorize-security-group-ingress --group-id $sgBff --ip-permissions "IpProtocol=tcp,FromPort=80,ToPort=80,IpRanges=[{CidrIp=0.0.0.0/0}]" 2>&1 | Out-Null
} catch { }  # si la regla ya existe, AWS responde con error y se ignora

# --- 3. nginx en la EC2 del BFF ---
Write-Host "3) nginx con el build en la EC2 del BFF"
$tmp = Join-Path $env:TEMP "frontend-nube"; New-Item -ItemType Directory -Force $tmp | Out-Null
tar -czf "$tmp\build.tgz" -C "$raiz\build" .
$nginx = @'
server {
  listen 80;
  root /usr/share/nginx/html;
  index index.html;
  location / { try_files $uri /index.html; }
  # los archivos con hash en el nombre no cambian: se pueden guardar; index.html no
  location /static/ { expires 30d; add_header Cache-Control "public, immutable"; try_files $uri =404; }
  location = /index.html { add_header Cache-Control "no-cache"; }
}
'@
[System.IO.File]::WriteAllText("$tmp\nginx.conf", ($nginx -replace "`r", ""), (New-Object System.Text.UTF8Encoding $false))
scp -i $Llave -o StrictHostKeyChecking=accept-new -q "$tmp\build.tgz" "$tmp\nginx.conf" "ec2-user@${IpBff}:/tmp/"
$remoto = @'
set -e
rm -rf ~/frontend-dist && mkdir -p ~/frontend-dist && tar xzf /tmp/build.tgz -C ~/frontend-dist
cp /tmp/nginx.conf ~/frontend-nginx.conf
sudo docker rm -f frontend >/dev/null 2>&1 || true
sudo docker run -d --name frontend --restart unless-stopped -p 80:80 \
  -v ~/frontend-dist:/usr/share/nginx/html:ro -v ~/frontend-nginx.conf:/etc/nginx/conf.d/default.conf:ro nginx:1.27-alpine >/dev/null
sleep 3
curl -s -o /dev/null -w 'nginx local: %{http_code}\n' localhost/
curl -s -o /dev/null -w 'ruta cualquiera: %{http_code}\n' localhost/una/ruta
'@
ssh -i $Llave "ec2-user@$IpBff" ($remoto -replace "`r", "")

# --- 4. rutas de la API Gateway ---
Write-Host "4) rutas de la API Gateway"
function Integracion($uri) {
  $id = Aws apigatewayv2 get-integrations --api-id $api --query "Items[?IntegrationUri=='$uri']|[0].IntegrationId" --output text
  if ($id -eq "None" -or [string]::IsNullOrWhiteSpace($id)) {
    $id = Aws apigatewayv2 create-integration --api-id $api --integration-type HTTP_PROXY --integration-method ANY --integration-uri $uri --payload-format-version 1.0 --query IntegrationId --output text
  }
  $id
}
function Ruta($clave, $integ, $auth) {
  $rid = Aws apigatewayv2 get-routes --api-id $api --query "Items[?RouteKey=='$clave']|[0].RouteId" --output text
  if ($rid -ne "None" -and -not [string]::IsNullOrWhiteSpace($rid)) { return }
  if ($auth) {
    Aws apigatewayv2 create-route --api-id $api --route-key $clave --target "integrations/$integ" --authorization-type JWT --authorizer-id $auth --query RouteKey --output text
  } else {
    Aws apigatewayv2 create-route --api-id $api --route-key $clave --target "integrations/$integ" --authorization-type NONE --query RouteKey --output text
  }
}
$authorizer = Aws apigatewayv2 get-authorizers --api-id $api --query "Items[?Name=='cognito']|[0].AuthorizerId" --output text
$intApi = Integracion "http://${IpBff}:8080/api/{proxy}"
$intFront = Integracion "http://${IpBff}:80/{proxy}"
$intRaiz = Integracion "http://${IpBff}:80/"
Ruta 'ANY /api/{proxy+}' $intApi $authorizer
Ruta 'OPTIONS /api/{proxy+}' $intApi $null
Ruta 'GET /{proxy+}' $intFront $null
Ruta 'GET /' $intRaiz $null
# las rutas de antes mandaban todo al BFF; con las nuevas sobran (y chocarían con GET /{proxy+})
foreach ($vieja in 'ANY /{proxy+}', 'OPTIONS /{proxy+}') {
  $rid = Aws apigatewayv2 get-routes --api-id $api --query "Items[?RouteKey=='$vieja']|[0].RouteId" --output text
  if ($rid -ne "None" -and -not [string]::IsNullOrWhiteSpace($rid)) { Aws apigatewayv2 delete-route --api-id $api --route-id $rid }
}

# --- 5. Cognito: URL de retorno y de cierre de sesión ---
Write-Host "5) Cognito: callback y logout"
Aws cognito-idp update-user-pool-client --user-pool-id $pool --client-id $client --client-name cleanfresh-spa `
  --allowed-o-auth-flows code --allowed-o-auth-flows-user-pool-client `
  --allowed-o-auth-scopes openid email profile "https://api.cleanfresh.com/access_as_user" `
  --callback-urls "http://localhost:3000/" "$url/" `
  --logout-urls "http://localhost:3000" "$url" "$url/" `
  --supported-identity-providers COGNITO `
  --explicit-auth-flows ALLOW_USER_SRP_AUTH ALLOW_REFRESH_TOKEN_AUTH --query UserPoolClient.ClientId --output text | Out-Null

Write-Host ""
Write-Host "Listo: $url/"

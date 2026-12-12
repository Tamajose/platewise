<#
Checks the Applink connection using the values in supabase/functions/.env.hosted.
Nothing is typed or printed: the key, relay token and callback tokens stay in that file.

  .\tools\applink-smoke.ps1 -Step basesize
  .\tools\applink-smoke.ps1 -Step otp -Phone 8801XXXXXXXXX
  .\tools\applink-smoke.ps1 -Step callbacks -Phone 8801XXXXXXXXX -ProjectRef abcdefgh
  .\tools\applink-smoke.ps1 -Step unregister -Phone 8801XXXXXXXXX                    (opt a number out)
  .\tools\applink-smoke.ps1 -Step unregister -Subscriber 'tel:<exact id from the verify reply>'
  .\tools\applink-smoke.ps1 -Step status -Phone 8801XXXXXXXXX -Subscriber 'tel:<other id>'   (Applink's view)
  .\tools\applink-smoke.ps1 -Step dispatch -ProjectRef abcdefgh                       (what is due now)
  .\tools\applink-smoke.ps1 -Step dispatch -ProjectRef abcdefgh -Kind summary -User <user id> -Force
#>
param(
  [Parameter(Mandatory)][ValidateSet('basesize', 'otp', 'callbacks', 'dispatch', 'unregister', 'status')][string]$Step,
  [string]$Phone,
  [string]$ProjectRef,
  [ValidateSet('summary', 'water', '')][string]$Kind = '',
  [string]$User,
  [string]$Subscriber,
  [switch]$Force,
  [string]$EnvFile = (Join-Path $PSScriptRoot '..\supabase\functions\.env.hosted')
)

$ErrorActionPreference = 'Stop'

# Read KEY=value lines, skipping blanks and comments, and removing surrounding quotes.
$cfg = @{}
foreach ($line in Get-Content -LiteralPath $EnvFile) {
  if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
    $cfg[$Matches[1]] = $Matches[2].Trim('"').Trim("'")
  }
}
function Need($name) {
  if (-not $cfg[$name]) { throw "$name is missing from $EnvFile" }
  $cfg[$name]
}

$base = if ($cfg['APPLINK_BASE_URL']) { $cfg['APPLINK_BASE_URL'].TrimEnd('/') } else { 'https://api.applink.com.bd' }
$headers = @{}
if ($cfg['APPLINK_RELAY_TOKEN']) { $headers['X-Relay-Token'] = $cfg['APPLINK_RELAY_TOKEN'] }

function Call($path, $fields) {
  $body = @{ applicationId = (Need 'APPLINK_APP_ID'); password = (Need 'APPLINK_PASSWORD') } + $fields
  Invoke-RestMethod -Method Post -Uri "$base$path" -ContentType 'application/json;charset=utf-8' `
    -Headers $headers -Body ($body | ConvertTo-Json) -TimeoutSec 20
}

function Show($reply) {
  # Show the reply, which holds no credentials.
  $reply | ConvertTo-Json -Depth 5
}

switch ($Step) {
  'basesize' {
    Show (Call '/subscription/query-base' @{})
  }
  'otp' {
    if (-not $Phone) { throw 'Pass -Phone 8801XXXXXXXXX (a whitelisted Banglalink number).' }
    $sent = Call '/otp/request' @{ subscriberId = "tel:$($Phone -replace '^\+', '')" }
    Show $sent
    if ($sent.statusCode -ne 'S1000') { return }
    $code = Read-Host 'OTP from the SMS'
    Show (Call '/otp/verify' @{ referenceNo = $sent.referenceNo; otp = $code })
  }
  'callbacks' {
    if (-not $ProjectRef) { throw 'Pass -ProjectRef <your Supabase project ref>.' }
    if (-not $Phone) { throw 'Pass -Phone 8801XXXXXXXXX.' }
    $root = "https://$ProjectRef.supabase.co/functions/v1"
    # Real notifications carry the application password in the body, and the function checks it.
    $fields = @{ subscriberId = "tel:$Phone"; status = 'REGISTERED'; timeStamp = (Get-Date -Format 'yyyyMMddHHmmss') }
    if ($cfg['APPLINK_PASSWORD']) { $fields['password'] = $cfg['APPLINK_PASSWORD'] }
    $sample = $fields | ConvertTo-Json
    function Post($token) {
      try {
        $r = Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$root/subscription-notify?token=$token" -ContentType 'application/json' -Body $sample
        "HTTP $([int]$r.StatusCode) $($r.Content)"
      } catch {
        $resp = $_.Exception.Response
        $text = if ($resp) { (New-Object IO.StreamReader($resp.GetResponseStream())).ReadToEnd() } else { $_.Exception.Message }
        "HTTP $([int]$resp.StatusCode) $text"
      }
    }
    Write-Host 'subscription-notify with the right token (expect HTTP 200 S1000):'
    Write-Host (Post (Need 'SUBSCRIPTION_NOTIFY_TOKEN'))
    Write-Host 'subscription-notify with a wrong token (expect HTTP 401 E1313):'
    Write-Host (Post 'wrong')
  }
  'dispatch' {
    if (-not $ProjectRef) { throw 'Pass -ProjectRef <your Supabase project ref>.' }
    $options = @{}
    if ($Kind) { $options['kind'] = $Kind }
    if ($User) { $options['user'] = $User }
    if ($Force) { $options['force'] = $true }
    try {
      $r = Invoke-WebRequest -UseBasicParsing -Method Post -Uri "https://$ProjectRef.supabase.co/functions/v1/sms-dispatch" `
        -ContentType 'application/json' -Headers @{ 'x-platewise-cleanup' = (Need 'PLATEWISE_CLEANUP_SECRET') } `
        -Body ($options | ConvertTo-Json)
      "HTTP $([int]$r.StatusCode) $($r.Content)"
    } catch {
      $resp = $_.Exception.Response
      $text = if ($resp) { (New-Object IO.StreamReader($resp.GetResponseStream())).ReadToEnd() } else { $_.Exception.Message }
      "HTTP $([int]$resp.StatusCode) $text"
    }
  }
  'unregister' {
    # -Subscriber takes the exact id Applink returned, which can be masked.
    $id = if ($Subscriber) { $Subscriber } elseif ($Phone) { "tel:$($Phone -replace '^\+', '')" } else { throw 'Pass -Phone 8801XXXXXXXXX, or -Subscriber with the exact id Applink returned.' }
    Show (Call '/subscription/send' @{ subscriberId = $id; action = '0' })
  }
  'status' {
    # Asks Applink what it holds for each id given: the plain number and/or an exact id.
    $ids = @()
    if ($Phone) { $ids += "tel:$($Phone -replace '^\+', '')" }
    if ($Subscriber) { $ids += $Subscriber }
    if ($ids.Count -eq 0) { throw 'Pass -Phone and/or -Subscriber.' }
    Show (Call '/subscription/getSubscriberChargingInfo' @{ subscriberIds = $ids })
  }
}

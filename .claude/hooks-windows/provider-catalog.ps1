# provider-catalog.ps1 — GENERATED FILE. DO NOT EDIT.
# DO NOT EDIT — generated from src/services/provider-catalog.js
# Regenerate with: node scripts/generate-provider-catalog.mjs
# content-hash: sha256:34ea8bdb37454333de0bf024c9bd5d85a35dcb24ead61f6f099917ffccae3d99
# Dot-source this file to load the catalog accessors; do not execute it.

$script:AgentVibesCatalogVersion = '34ea8bdb37454333'

$script:CatalogDefaults = @{
  'soprano' = 'soprano-default'
  'piper' = 'en_US-lessac-medium'
  'kokoro' = 'af_heart'
  'elevenlabs' = 'Talia'
  'macos' = 'Samantha'
  'windows-sapi' = ''
  'windows-piper' = 'en_US-lessac-medium'
}

$script:CatalogDisplayNames = @{
  'soprano' = 'Soprano TTS'
  'piper' = 'Piper TTS'
  'kokoro' = 'Kokoro TTS'
  'elevenlabs' = 'ElevenLabs'
  'macos' = 'macOS Say'
  'windows-sapi' = 'Windows SAPI'
  'windows-piper' = 'Piper TTS'
}

$script:CatalogAlias = @{
  'macos-say' = 'macos'
  'say' = 'macos'
  'sapi' = 'windows-sapi'
}

$script:CatalogPlatform = @{
  'unix' = @('soprano','piper','kokoro','elevenlabs')
  'darwin' = @('soprano','piper','kokoro','elevenlabs','macos')
  'windows' = @('soprano','kokoro','windows-sapi','windows-piper')
}

$script:CatalogVoices = @{
  'soprano' = @('soprano-default')
  'piper' = @()
  'kokoro' = @('af_heart','af_alloy','af_aoede','af_bella','af_jessica','af_kore','af_nicole','af_nova','af_river','af_sarah','af_sky','am_adam','am_echo','am_eric','am_fenrir','am_liam','am_michael','am_onyx','am_puck','bf_alice','bf_emma','bf_isabella','bf_lily','bm_daniel','bm_fable','bm_george','bm_lewis','jf_alpha','jf_gongitsune','jf_nezumi','jf_tebukuro','jm_kumo','zf_xiaobei','zf_xiaoni','zf_xiaoxiao','zf_xiaoyi','zm_yunxi','zm_yunxia','zm_yunyang','ef_dora','em_alex','em_santa','ff_siwis','hf_alpha','hm_omega','if_sara','im_nicola','pf_dora','pm_alex','pm_santa','kf_alpha','km_hyunsu')
  'elevenlabs' = @('Talia','Darian','Elara','Baxter','Eldrin','Callum','Elowen','Kaelen','Lawrence','Alicia','Maisie','Warren','Jade','Eddie','Caleb','Sawyer','Finley','Florence','Wyatt')
  'macos' = @()
  'windows-sapi' = @()
  'windows-piper' = @()
}

$script:CatalogElevenLabs = @{
  'talia' = 'OZ0L6eISlOejga3XjDFt'
  'darian' = 'gOupLcAkjEnguROwi4oS'
  'elara' = 'WQP7cQUF5aAS6Axh5yaa'
  'baxter' = 'jSuBIjxMKhqIfb0wCK1F'
  'eldrin' = '6WwXjDDEMyNmFG95zycZ'
  'callum' = '5OSluWlAJntR1KG2pWaB'
  'elowen' = 'dvbL7qkNGZY1IqPGZAjM'
  'kaelen' = '10NkTYmU7tSz3Kkl3Lex'
  'lawrence' = 'ktkP7Nsj67dw2zcplQYt'
  'alicia' = 'BFd5oBc2DDna33pSi4Gf'
  'maisie' = 'QtY3JBOUKEB5xzrRfOKc'
  'warren' = '7QN34D2r3hCNwbOYIeK0'
  'jade' = 'g7LVvkPWALzPxOQbF6OE'
  'eddie' = 'l7kNoIfnJKPg7779LI2t'
  'caleb' = 'AaOhDHYJ1XLZk74lXhdE'
  'sawyer' = '8dEUmyPMdDdK91vboYih'
  'finley' = 'fnYMz3F5gMEDGMWcH1ex'
  'florence' = '22N9cF8z0o7y23njdyaY'
  'wyatt' = 'FrS6cKLB1wg4WYgPa9GW'
}

function Get-CatalogCanonicalProvider {
  param([Parameter(Mandatory)][string]$Provider)
  $key = $Provider.Trim().ToLowerInvariant()
  if ($script:CatalogDefaults.ContainsKey($key)) { return $key }
  if ($script:CatalogAlias.ContainsKey($key)) { return $script:CatalogAlias[$key] }
  return $null
}

function Get-CatalogDefaultVoice {
  param([Parameter(Mandatory)][string]$Provider)
  $p = Get-CatalogCanonicalProvider $Provider
  if ($null -eq $p) { return $null }
  return $script:CatalogDefaults[$p]
}

function Get-CatalogDisplayName {
  param([Parameter(Mandatory)][string]$Provider)
  $p = Get-CatalogCanonicalProvider $Provider
  if ($null -eq $p) { return $Provider }
  return $script:CatalogDisplayNames[$p]
}

function Get-CatalogProvidersForPlatform {
  param([Parameter(Mandatory)][string]$Platform)
  $key = $Platform.Trim().ToLowerInvariant()
  if ($script:CatalogPlatform.ContainsKey($key)) { return $script:CatalogPlatform[$key] }
  return @()
}

function Get-CatalogVoices {
  param([Parameter(Mandatory)][string]$Provider)
  $p = Get-CatalogCanonicalProvider $Provider
  if ($null -eq $p) { return @() }
  return $script:CatalogVoices[$p]
}

function Test-CatalogVoice {
  param([Parameter(Mandatory)][string]$Provider, [Parameter(Mandatory)][AllowEmptyString()][string]$Voice)
  $p = Get-CatalogCanonicalProvider $Provider
  if ($null -eq $p) { return $null }
  $lc = $Voice.Trim().ToLowerInvariant()
  switch ($p) {
    'kokoro' {
      if ($script:CatalogVoices['kokoro'] -contains $lc) { return $lc }
      return $null
    }
    'elevenlabs' {
      if ($script:CatalogElevenLabs.ContainsKey($lc)) { return $script:CatalogElevenLabs[$lc] }
      if ($Voice -match '^[A-Za-z0-9]{20}$') { return $Voice }
      return $null
    }
    'soprano' {
      if ($lc -eq '' -or $lc -eq 'soprano' -or $lc -eq 'soprano-default') { return 'soprano-default' }
      return $null
    }
    { $_ -eq 'piper' -or $_ -eq 'windows-piper' } {
      if ($Voice -match '^[a-z]{2,3}_[A-Z]{2}-' -or $Voice -like '*::*') { return $Voice }
      return $null
    }
    default {
      if ($Voice -ne '') { return $Voice }
      if ($p -eq 'windows-sapi') { return '' }
      return $null
    }
  }
}

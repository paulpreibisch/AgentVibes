#!/usr/bin/env bash
#
# elevenlabs-voices.sh — GENERATED FILE. DO NOT EDIT.
# DO NOT EDIT — generated from src/services/provider-catalog.js
# Regenerate with: node scripts/generate-provider-catalog.mjs
# content-hash: sha256:34ea8bdb37454333de0bf024c9bd5d85a35dcb24ead61f6f099917ffccae3d99
#
# SINGLE SOURCE OF TRUTH for the ElevenLabs voice catalog on the shell side.
# Source it, do not execute it. Consumed by play-tts-elevenlabs.sh and
# voice-manager.sh. These are ElevenLabs Infinity replacement voices for the
# Default voices retiring on December 31, 2026 (Voice Library voices require
# a paid ElevenLabs API plan).

# Guard against double-sourcing.
[ -n "${_AGENTVIBES_ELEVENLABS_VOICES_LOADED:-}" ] && return 0
_AGENTVIBES_ELEVENLABS_VOICES_LOADED=1

# Default voice used when none is configured.
ELEVENLABS_DEFAULT_VOICE="Talia"

# Print the catalog voice names, one per line (bash-3.2-safe replacement for the
# old associative-array key expansion "${!ELEVENLABS_VOICE_IDS[@]}").
elevenlabs_voice_names() {
  printf '%s\n' 'Talia' 'Darian' 'Elara' 'Baxter' 'Eldrin' 'Callum' 'Elowen' 'Kaelen' 'Lawrence' 'Alicia' 'Maisie' 'Warren' 'Jade' 'Eddie' 'Caleb' 'Sawyer' 'Finley' 'Florence' 'Wyatt'
}

# Resolve a user-supplied name (case-insensitive) OR a raw voice_id to a canonical
# voice_id. Echoes the id and returns 0 on success; returns 1 if the input matches
# no catalog name and is not a raw-id shape. bash-3.2-safe: case statement + tr fold
# (no associative arrays, no case-modifying expansions).
elevenlabs_resolve_voice() {
  local query lc
  query="${1:-}"
  [ -z "$query" ] && return 1
  lc="$(printf '%s' "$query" | tr '[:upper:]' '[:lower:]')"
  case "$lc" in
    'talia') printf '%s' 'OZ0L6eISlOejga3XjDFt'; return 0 ;;
    'darian') printf '%s' 'gOupLcAkjEnguROwi4oS'; return 0 ;;
    'elara') printf '%s' 'WQP7cQUF5aAS6Axh5yaa'; return 0 ;;
    'baxter') printf '%s' 'jSuBIjxMKhqIfb0wCK1F'; return 0 ;;
    'eldrin') printf '%s' '6WwXjDDEMyNmFG95zycZ'; return 0 ;;
    'callum') printf '%s' '5OSluWlAJntR1KG2pWaB'; return 0 ;;
    'elowen') printf '%s' 'dvbL7qkNGZY1IqPGZAjM'; return 0 ;;
    'kaelen') printf '%s' '10NkTYmU7tSz3Kkl3Lex'; return 0 ;;
    'lawrence') printf '%s' 'ktkP7Nsj67dw2zcplQYt'; return 0 ;;
    'alicia') printf '%s' 'BFd5oBc2DDna33pSi4Gf'; return 0 ;;
    'maisie') printf '%s' 'QtY3JBOUKEB5xzrRfOKc'; return 0 ;;
    'warren') printf '%s' '7QN34D2r3hCNwbOYIeK0'; return 0 ;;
    'jade') printf '%s' 'g7LVvkPWALzPxOQbF6OE'; return 0 ;;
    'eddie') printf '%s' 'l7kNoIfnJKPg7779LI2t'; return 0 ;;
    'caleb') printf '%s' 'AaOhDHYJ1XLZk74lXhdE'; return 0 ;;
    'sawyer') printf '%s' '8dEUmyPMdDdK91vboYih'; return 0 ;;
    'finley') printf '%s' 'fnYMz3F5gMEDGMWcH1ex'; return 0 ;;
    'florence') printf '%s' '22N9cF8z0o7y23njdyaY'; return 0 ;;
    'wyatt') printf '%s' 'FrS6cKLB1wg4WYgPa9GW'; return 0 ;;
  esac
  # Already a raw ElevenLabs voice_id.
  [[ "$query" =~ ^[A-Za-z0-9]{20}$ ]] && { printf '%s' "$query"; return 0; }
  return 1
}

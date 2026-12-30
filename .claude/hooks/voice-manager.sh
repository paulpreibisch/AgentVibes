#!/usr/bin/env bash
#
# File: .claude/hooks/voice-manager.sh
#
# AgentVibes - Finally, your AI Agents can Talk Back! Text-to-Speech WITH personality for AI Assistants!
# Website: https://agentvibes.org
# Repository: https://github.com/paulpreibisch/AgentVibes
#
# Co-created by Paul Preibisch with Claude AI
# Copyright (c) 2025 Paul Preibisch
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# DISCLAIMER: This software is provided "AS IS", WITHOUT WARRANTY OF ANY KIND,
# express or implied. Use at your own risk. See the Apache License for details.
#
# ---
#
# @fileoverview Voice Manager - Unified voice management for Piper and macOS providers
# @context Central interface for listing, switching, previewing, and replaying TTS voices across providers
# @architecture Provider-aware operations with dynamic voice listing based on active provider
# @dependencies piper-voice-manager.sh (Piper voices), provider-manager.sh
# @entrypoints Called by /agent-vibes:switch, /agent-vibes:list, /agent-vibes:whoami, /agent-vibes:replay commands
# @patterns Provider abstraction, numbered selection UI, silent mode for programmatic switching
# @related piper-voice-manager.sh, .claude/tts-voice.txt, .claude/audio/ (replay)

# Get script directory (physical path for sourcing files)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

# Bash 3.2 compatible lowercase function (macOS ships with bash 3.2)
# ${var,,} syntax requires bash 4.0+
to_lower() {
  echo "$1" | tr '[:upper:]' '[:lower:]'
}

# Source the generated Provider Catalog (bash-3.2-safe SSOT accessors) when present.
# FAIL-SAFE: consumers probe `type catalog_* >/dev/null 2>&1` and fall back to the
# legacy regex/hardcoded behavior when the artifact is missing (installed-tree skew)
# — mirrors play-tts.sh's PLAN_OK legacy fallback. Switch/list never break on a
# missing catalog. Double-sourcing is guarded inside provider-catalog.sh.
_load_provider_catalog() {
  if [[ -f "$SCRIPT_DIR/provider-catalog.sh" ]]; then
    # shellcheck source=/dev/null
    source "$SCRIPT_DIR/provider-catalog.sh" 2>/dev/null || true
  fi
}

# Determine target .claude directory based on context
# Priority:
# 1. CLAUDE_PROJECT_DIR env var (set by MCP for project-specific settings)
# 2. Script location (for direct slash command usage)
# 3. Global ~/.claude (fallback)

# SECURITY: Canonicalize path to prevent traversal (#128)
if [[ -n "${CLAUDE_PROJECT_DIR:-}" ]]; then
  CLAUDE_PROJECT_DIR=$(cd "${CLAUDE_PROJECT_DIR}" 2>/dev/null && pwd -P) || CLAUDE_PROJECT_DIR=""
fi
if [[ -n "${CLAUDE_PROJECT_DIR:-}" ]] && [[ -d "$CLAUDE_PROJECT_DIR/.claude" ]]; then
  # MCP context: Use the project directory where MCP was invoked
  CLAUDE_DIR="$CLAUDE_PROJECT_DIR/.claude"
else
  # Direct usage context: Use script location
  SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  CLAUDE_DIR="$(dirname "$SCRIPT_PATH")"

  # If script is in global ~/.claude, use that
  if [[ "$CLAUDE_DIR" == "$HOME/.claude" ]]; then
    CLAUDE_DIR="$HOME/.claude"
  elif [[ ! -d "$CLAUDE_DIR" ]]; then
    # Fallback to global if directory doesn't exist
    CLAUDE_DIR="$HOME/.claude"
  fi
fi

VOICE_FILE="$CLAUDE_DIR/tts-voice.txt"

# Helper function to get default voice based on active provider
get_default_voice() {
  local provider_file="$CLAUDE_DIR/tts-provider.txt"
  [[ ! -f "$provider_file" ]] && provider_file="$HOME/.claude/tts-provider.txt"

  local active_provider="piper"
  [[ -f "$provider_file" ]] && active_provider=$(cat "$provider_file")

  case "$active_provider" in
    piper)
      # Piper default sourced from the generated Provider Catalog (SSOT, AVI-S9.4).
      # FAIL-SAFE: legacy literal if the catalog artifact is missing (installed-tree skew).
      _load_provider_catalog
      if type catalog_default_voice >/dev/null 2>&1; then
        catalog_default_voice piper
      else
        echo "en_US-lessac-medium"  # Piper default (legacy fallback)
      fi
      ;;
    macos)
      echo "Samantha"  # macOS default
      ;;
    *)
      # Default to Piper — same catalog-sourced value, same fail-safe.
      _load_provider_catalog
      if type catalog_default_voice >/dev/null 2>&1; then
        catalog_default_voice piper
      else
        echo "en_US-lessac-medium"  # Default to Piper (legacy fallback)
      fi
      ;;
  esac
}

case "$1" in
  list)
    # Get active provider
    PROVIDER_FILE="$CLAUDE_DIR/tts-provider.txt"
    if [[ ! -f "$PROVIDER_FILE" ]]; then
      PROVIDER_FILE="$HOME/.claude/tts-provider.txt"
    fi

    ACTIVE_PROVIDER="piper"  # default
    if [ -f "$PROVIDER_FILE" ]; then
      ACTIVE_PROVIDER=$(tr -d '[:space:]' < "$PROVIDER_FILE")
    fi

    CURRENT_VOICE=$(cat "$VOICE_FILE" 2>/dev/null || get_default_voice)

    # Use Node.js formatter for beautiful boxen display
    PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    FORMATTER="$PROJECT_ROOT/src/cli/list-voices.js"

    if [[ "$ACTIVE_PROVIDER" == "piper" || "$ACTIVE_PROVIDER" == "ssh-remote" || "$ACTIVE_PROVIDER" == "agentvibes-receiver" ]]; then
      # Get voice directory for Piper
      if [[ -f "$SCRIPT_DIR/piper-voice-manager.sh" ]]; then
        source "$SCRIPT_DIR/piper-voice-manager.sh"
        VOICE_DIR=$(get_voice_storage_dir)

        # Use Node.js formatter if available
        if [[ -f "$FORMATTER" ]] && command -v node &> /dev/null; then
          node "$FORMATTER" "piper" "$CURRENT_VOICE" "$VOICE_DIR"
        else
          # Fallback to plain text display
          echo "🎤 Available Piper TTS Voices:"
          echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

          VOICE_LIST=()
          for onnx_file in "$VOICE_DIR"/*.onnx; do
            if [[ -f "$onnx_file" ]]; then
              voice=$(basename "$onnx_file" .onnx)
              if [ "$voice" = "$CURRENT_VOICE" ]; then
                VOICE_LIST+=("  ▶ $voice (current)")
              else
                VOICE_LIST+=("    $voice")
              fi
            fi
          done

          if [[ ${#VOICE_LIST[@]} -eq 0 ]]; then
            echo "  (No Piper voices downloaded yet)"
          else
            printf "%s\n" "${VOICE_LIST[@]}" | sort
          fi
          echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        fi
      fi
    elif [[ "$ACTIVE_PROVIDER" == "macos" ]]; then
      # Use Node.js formatter if available
      if [[ -f "$FORMATTER" ]] && command -v node &> /dev/null; then
        node "$FORMATTER" "macos" "$CURRENT_VOICE"
      else
        # Fallback to plain text display
        echo "🎤 Available macOS TTS Voices:"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

        if [[ "$(uname -s)" == "Darwin" ]]; then
          say -v ? 2>/dev/null | while read -r line; do
            voice=$(echo "$line" | awk '{print $1}')
            lang=$(echo "$line" | awk '{print $2}')
            if [ "$voice" = "$CURRENT_VOICE" ]; then
              printf "  ▶ %-15s %s (current)\n" "$voice" "$lang"
            else
              printf "    %-15s %s\n" "$voice" "$lang"
            fi
          done
        else
          echo "  (macOS voices only available on macOS)"
        fi
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
      fi
    elif [[ "$ACTIVE_PROVIDER" == "kokoro" ]]; then
      if [[ -f "$FORMATTER" ]] && command -v node &> /dev/null; then
        node "$FORMATTER" "kokoro" "$CURRENT_VOICE"
      else
        echo "🎤 Available Kokoro TTS Voices:"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        _load_provider_catalog
        if type catalog_list_voices >/dev/null 2>&1; then
          # All ~54 ids from the SSOT, one per line (catalog order = grouped by lang prefix).
          catalog_list_voices kokoro | sed 's/^/  /'
        else
          # FAIL-SAFE legacy path (catalog artifact missing) — degraded, never dead.
          echo "  af_heart af_bella af_nicole af_sarah af_sky   (American, female)"
          echo "  am_adam am_michael am_onyx am_puck            (American, male)"
          echo "  bf_emma bf_lily  bm_george bm_daniel          (British)"
          echo "  jf_alpha (Japanese) zf_xiaoxiao (Mandarin) ef_dora (Spanish)"
        fi
        echo "  (current: $CURRENT_VOICE)"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
      fi
    elif [[ "$ACTIVE_PROVIDER" == "elevenlabs" ]]; then
      if [[ -f "$FORMATTER" ]] && command -v node &> /dev/null; then
        node "$FORMATTER" "elevenlabs" "$CURRENT_VOICE"
      else
        echo "🎤 Available ElevenLabs Voices:"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        if [[ -f "$SCRIPT_DIR/elevenlabs-voices.sh" ]]; then
          # shellcheck source=/dev/null
          source "$SCRIPT_DIR/elevenlabs-voices.sh"
          elevenlabs_voice_names | sort | sed 's/^/  /'
        fi
        echo "  (current: $CURRENT_VOICE)"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
      fi
    elif [[ "$ACTIVE_PROVIDER" == "soprano" ]]; then
      # Soprano is a single-voice provider (voiceModel: single) — list its one
      # canonical voice from the generated Provider Catalog (SSOT, AVI-S9.4).
      if [[ -f "$FORMATTER" ]] && command -v node &> /dev/null; then
        node "$FORMATTER" "soprano" "$CURRENT_VOICE"
      else
        echo "🎤 Available Soprano TTS Voices:"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        _load_provider_catalog
        if type catalog_list_voices >/dev/null 2>&1; then
          catalog_list_voices soprano | sed 's/^/  /'
        else
          # FAIL-SAFE legacy path (catalog artifact missing): single canonical voice.
          echo "  soprano-default"
        fi
        echo "  (current: $CURRENT_VOICE)"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
      fi
    else
      echo "❌ Unknown provider: $ACTIVE_PROVIDER"
      echo ""
      echo "Available providers:"
      # Derived from the generated Provider Catalog (SSOT, AVI-S9.4) so a new
      # provider never silently goes missing from this help text again.
      _load_provider_catalog
      if type catalog_providers_for_platform >/dev/null 2>&1; then
        while IFS= read -r _pid; do
          echo "  - $_pid ($(catalog_display_name "$_pid"))"
        done < <(catalog_providers_for_platform unix)
      else
        # FAIL-SAFE legacy path (catalog artifact missing).
        echo "  - piper (Free, Offline)"
        echo "  - macos (Built-in, macOS only)"
        echo "  - kokoro (Neural, local)"
        echo "  - elevenlabs (Cloud, API key)"
      fi
      echo ""
      echo "Switch provider with: /agent-vibes:provider switch piper"
    fi
    ;;

  preview)
    echo "❌ Preview feature is not supported for this provider"
    echo ""
    echo "Try switching to a voice to hear it:"
    echo "  /agent-vibes:switch <voice-name>"
    echo ""
    echo "Or list available voices:"
    echo "  /agent-vibes:list"
    ;;

  switch)
    VOICE_NAME="$2"
    SILENT_MODE=false

    # Check for --silent flag
    if [[ "$2" == "--silent" ]] || [[ "$3" == "--silent" ]]; then
      SILENT_MODE=true
      # If --silent is first arg, voice name is in $3
      [[ "$2" == "--silent" ]] && VOICE_NAME="$3"
    fi

    if [[ -z "$VOICE_NAME" ]]; then
      echo "❌ No voice name provided"
      echo ""
      echo "Usage: /agent-vibes:switch <voice-name>"
      echo ""
      echo "List available voices with: /agent-vibes:list"
      exit 1
    fi

    # Detect active TTS provider
    PROVIDER_FILE=""
    if [[ -f "$CLAUDE_DIR/tts-provider.txt" ]]; then
      PROVIDER_FILE="$CLAUDE_DIR/tts-provider.txt"
    elif [[ -f "$HOME/.claude/tts-provider.txt" ]]; then
      PROVIDER_FILE="$HOME/.claude/tts-provider.txt"
    fi

    ACTIVE_PROVIDER="piper"  # default
    if [[ -n "$PROVIDER_FILE" ]]; then
      ACTIVE_PROVIDER=$(tr -d '[:space:]' < "$PROVIDER_FILE")
    fi

    # Voice lookup strategy depends on active provider
    if [[ "$ACTIVE_PROVIDER" == "macos" ]]; then
      # macOS voice lookup using say -v ?
      if [[ "$(uname -s)" != "Darwin" ]]; then
        echo "❌ macOS voices only available on macOS"
        echo "Switch to another provider: /agent-vibes:provider switch piper"
        exit 1
      fi

      # Check if voice exists (case-insensitive match against first column)
      FOUND=""
      while IFS= read -r line; do
        voice=$(echo "$line" | awk '{print $1}')
        if [[ "$(to_lower "$voice")" == "$(to_lower "$VOICE_NAME")" ]]; then
          FOUND="$voice"
          break
        fi
      done < <(say -v ? 2>/dev/null)

      if [[ -z "$FOUND" ]]; then
        echo "❌ macOS voice not found: $VOICE_NAME"
        echo ""
        echo "Available macOS voices:"
        say -v ? 2>/dev/null | awk '{printf "  - %-15s %s\n", $1, $2}' | head -20
        echo "  ... (use /agent-vibes:list to see all)"
        exit 1
      fi
    elif [[ "$ACTIVE_PROVIDER" == "piper" || "$ACTIVE_PROVIDER" == "ssh-remote" || "$ACTIVE_PROVIDER" == "agentvibes-receiver" ]]; then
      # Piper voice lookup (also used by transport providers — receiver uses piper)
      source "$SCRIPT_DIR/piper-voice-manager.sh"
      VOICE_DIR=$(get_voice_storage_dir)

      # Friendly name resolution: Check if voice-metadata.json exists
      # SECURITY: Use realpath to prevent symlink attacks
      METADATA_FILE="$(realpath "$SCRIPT_DIR/../../.agentvibes/config/voice-metadata.json" 2>/dev/null || echo "")"
      if [[ -f "$METADATA_FILE" ]] && command -v jq >/dev/null 2>&1; then
        # Try to resolve friendly name to Piper ID
        RESOLVED_VOICE=$(jq -r --arg name "$(to_lower "$VOICE_NAME")" '
          .voices | to_entries[] |
          select(.key == $name or (.value.displayName | ascii_downcase) == $name) |
          .value.id
        ' "$METADATA_FILE" 2>/dev/null | head -1)

        if [[ -n "$RESOLVED_VOICE" ]]; then
          # SECURITY: Validate resolved voice — allow multi-speaker (::) separator and period/colon/slash
          if [[ "$RESOLVED_VOICE" =~ ^[a-zA-Z0-9_.:\/-]+$ ]]; then
            echo "🔍 Resolved friendly name '$VOICE_NAME' → '$RESOLVED_VOICE'"
            VOICE_NAME="$RESOLVED_VOICE"
          else
            echo "⚠️  Warning: Invalid voice ID in metadata, ignoring resolution"
          fi
        fi
      fi

      # Check if voice file exists (case-insensitive)
      FOUND=""
      shopt -s nullglob
      for onnx_file in "$VOICE_DIR"/*.onnx; do
        if [[ -f "$onnx_file" ]]; then
          voice=$(basename "$onnx_file" .onnx)
          if [[ "$(to_lower "$voice")" == "$(to_lower "$VOICE_NAME")" ]]; then
            FOUND="$voice"
            break
          fi
        fi
      done
      shopt -u nullglob

      # If not found, check multi-speaker registry
      if [[ -z "$FOUND" ]] && [[ -f "$SCRIPT_DIR/piper-multispeaker-registry.sh" ]]; then
        source "$SCRIPT_DIR/piper-multispeaker-registry.sh"

        MULTISPEAKER_INFO=$(get_multispeaker_info "$VOICE_NAME")
        if [[ -n "$MULTISPEAKER_INFO" ]]; then
          MODEL="${MULTISPEAKER_INFO%%:*}"
          SPEAKER_ID="${MULTISPEAKER_INFO#*:}"

          # Verify the model file exists
          if [[ -f "$VOICE_DIR/${MODEL}.onnx" ]]; then
            # Store speaker name in tts-voice.txt
            echo "$VOICE_NAME" > "$VOICE_FILE"

            # Store model and speaker ID separately for play-tts-piper.sh
            echo "$MODEL" > "$CLAUDE_DIR/tts-piper-model.txt"
            echo "$SPEAKER_ID" > "$CLAUDE_DIR/tts-piper-speaker-id.txt"

            DESCRIPTION=$(get_multispeaker_description "$VOICE_NAME")
            echo "✅ Multi-speaker voice switched to: $VOICE_NAME"
            echo "🎤 Model: $MODEL.onnx (Speaker ID: $SPEAKER_ID)"
            if [[ -n "$DESCRIPTION" ]]; then
              echo "📝 Description: $DESCRIPTION"
            fi

            # Have the new voice introduce itself (unless silent mode)
            if [[ "$SILENT_MODE" != "true" ]]; then
              PLAY_TTS="$SCRIPT_DIR/play-tts.sh"
              if [ -x "$PLAY_TTS" ]; then
                "$PLAY_TTS" "Hi, I'm $VOICE_NAME. I'll be your voice assistant moving forward." > /dev/null 2>&1 &
              fi

              echo ""
              echo "💡 Tip: TTS is automatic via post-response hook"
              echo "   To mute: /agent-vibes:mute | To unmute: /agent-vibes:unmute"
            fi
            exit 0
          else
            echo "❌ Multi-speaker model not found: $MODEL.onnx"
            echo ""
            echo "Download it with: /agent-vibes:provider download"
            exit 1
          fi
        fi
      fi

      # In test mode, allow switching to any voice name without file validation
      if [[ -z "$FOUND" ]] && [[ "${AGENTVIBES_TEST_MODE:-false}" != "true" ]]; then
        echo "❌ Piper voice not found: $VOICE_NAME"
        echo ""
        echo "Available Piper voices:"
        shopt -s nullglob
        for onnx_file in "$VOICE_DIR"/*.onnx; do
          if [[ -f "$onnx_file" ]]; then
            echo "  - $(basename "$onnx_file" .onnx)"
          fi
        done | sort
        shopt -u nullglob
        echo ""
        if [[ -f "$SCRIPT_DIR/piper-multispeaker-registry.sh" ]]; then
          echo "Multi-speaker voices (requires 16Speakers.onnx):"
          source "$SCRIPT_DIR/piper-multispeaker-registry.sh"
          for entry in "${MULTISPEAKER_VOICES[@]}"; do
            name="${entry%%:*}"
            echo "  - $name"
          done | sort
          echo ""
        fi
        echo "Download extra voices with: /agent-vibes:provider download"
        exit 1
      fi
    elif [[ "$ACTIVE_PROVIDER" == "kokoro" ]]; then
      # Kokoro switch-time validation via the generated Provider Catalog (SSOT):
      # MEMBERSHIP + canonical case-fold (AF_HEART → af_heart), so a typo like
      # `af_hart` is rejected HERE and never reaches tts-voice.txt to die silently
      # at the model. Escape hatch AGENTVIBES_ALLOW_UNLISTED_VOICE=1 bypasses
      # MEMBERSHIP (not shape) so a voice from a newer kokoro model still switches.
      # FAIL-SAFE: if the catalog artifact is missing (installed-tree skew) we fall
      # back to the legacy shape-only regex — degraded, never dead.
      _load_provider_catalog
      KOKORO_VOICE_LC="$(to_lower "$VOICE_NAME")"
      if type catalog_validate_voice >/dev/null 2>&1; then
        _KOKORO_CANON="$(catalog_validate_voice kokoro "$VOICE_NAME" 2>/dev/null || true)"
        if [[ -n "$_KOKORO_CANON" ]]; then
          FOUND="$_KOKORO_CANON"
        elif [[ "${AGENTVIBES_ALLOW_UNLISTED_VOICE:-}" == "1" ]] && [[ "$KOKORO_VOICE_LC" =~ ^[a-z]{2}_[a-z0-9_]+$ ]]; then
          echo "⚠️  '$VOICE_NAME' is not in the shipped Kokoro catalog; allowing it (AGENTVIBES_ALLOW_UNLISTED_VOICE=1)." >&2
          FOUND="$KOKORO_VOICE_LC"
        else
          echo "❌ Kokoro voice not found: $VOICE_NAME"
          echo ""
          echo "That is not a known Kokoro voice. Examples:"
          echo "  - af_heart, af_bella, af_nicole   (American English, female)"
          echo "  - am_adam, am_michael             (American English, male)"
          echo "  - bf_emma, bf_lily                (British English, female)"
          echo "  - bm_george, bm_daniel            (British English, male)"
          echo "  - jf_alpha (Japanese), zf_xiaoxiao (Mandarin), ef_dora (Spanish)"
          echo ""
          echo "Set AGENTVIBES_ALLOW_UNLISTED_VOICE=1 to allow a newer-model voice."
          echo "List all Kokoro voices with: /agent-vibes:list"
          exit 1
        fi
      else
        # FAIL-SAFE legacy path (catalog artifact missing): shape-only regex.
        if [[ "$KOKORO_VOICE_LC" =~ ^[a-z]{2}_[a-z0-9_]+$ ]]; then
          FOUND="$KOKORO_VOICE_LC"
        else
          echo "❌ Kokoro voice not found: $VOICE_NAME"
          echo ""
          echo "Kokoro voice ids look like <lang><sex>_name. Examples:"
          echo "  - af_heart, af_bella, af_nicole   (American English, female)"
          echo "  - am_adam, am_michael             (American English, male)"
          echo "  - bf_emma, bf_lily                (British English, female)"
          echo "  - bm_george, bm_daniel            (British English, male)"
          echo "  - jf_alpha (Japanese), zf_xiaoxiao (Mandarin), ef_dora (Spanish)"
          echo ""
          echo "List all Kokoro voices with: /agent-vibes:list"
          exit 1
        fi
      fi
    elif [[ "$ACTIVE_PROVIDER" == "elevenlabs" ]]; then
      # ElevenLabs voice lookup — resolve a friendly name (case-insensitive) OR a
      # raw voice_id to the canonical voice_id and save THAT (play-tts-elevenlabs.sh
      # accepts a raw id directly). Resolution is bash-native via the shared catalog
      # (elevenlabs-voices.sh) — the SAME source the synth hook uses — so it works
      # in installed deployments with no Node dependency.
      EL_RESOLVED=""
      if [[ -f "$SCRIPT_DIR/elevenlabs-voices.sh" ]]; then
        # shellcheck source=/dev/null
        source "$SCRIPT_DIR/elevenlabs-voices.sh"
        EL_RESOLVED="$(elevenlabs_resolve_voice "$VOICE_NAME" 2>/dev/null || true)"
      elif [[ "$VOICE_NAME" =~ ^[A-Za-z0-9]{20}$ ]]; then
        # Catalog missing but the input is already a raw voice_id — accept it.
        EL_RESOLVED="$VOICE_NAME"
      fi
      if [[ -n "$EL_RESOLVED" ]]; then
        FOUND="$EL_RESOLVED"
      else
        echo "❌ ElevenLabs voice not found: $VOICE_NAME"
        echo ""
        echo "ElevenLabs voices include: Talia, Darian, Elara, Eldrin, Callum, Alicia,"
        echo "Maisie, Warren, Jade, Eddie, Sawyer, Finley, Florence, Wyatt (or a raw voice_id)."
        echo ""
        echo "List all ElevenLabs voices with: /agent-vibes:list"
        exit 1
      fi
    elif [[ "$ACTIVE_PROVIDER" == "soprano" ]]; then
      # Soprano switch-time validation via the generated Provider Catalog (SSOT):
      # voiceModel `single` — accepts '', 'soprano', 'soprano-default' (case-insensitive)
      # and canonicalizes to 'soprano-default'; anything else is rejected here so a
      # typo never reaches tts-voice.txt. FAIL-SAFE: if the catalog artifact is
      # missing, the same fixed rule is applied hardcoded (soprano has exactly one
      # voice — this rule never drifts).
      _load_provider_catalog
      SOPRANO_CANON=""
      if type catalog_validate_voice >/dev/null 2>&1; then
        SOPRANO_CANON="$(catalog_validate_voice soprano "$VOICE_NAME" 2>/dev/null || true)"
      else
        case "$(to_lower "$VOICE_NAME")" in
          ''|soprano|soprano-default) SOPRANO_CANON="soprano-default" ;;
        esac
      fi
      if [[ -n "$SOPRANO_CANON" ]]; then
        FOUND="$SOPRANO_CANON"
      else
        echo "❌ Soprano voice not found: $VOICE_NAME"
        echo ""
        echo "Soprano TTS has a single voice: soprano-default"
        echo "(accepts '', 'soprano', or 'soprano-default')."
        exit 1
      fi
    else
      echo "❌ Unknown provider: $ACTIVE_PROVIDER"
      echo ""
      echo "Available providers:"
      # Derived from the generated Provider Catalog (SSOT, AVI-S9.4).
      _load_provider_catalog
      if type catalog_providers_for_platform >/dev/null 2>&1; then
        while IFS= read -r _pid; do
          echo "  - $_pid ($(catalog_display_name "$_pid"))"
        done < <(catalog_providers_for_platform unix)
      else
        # FAIL-SAFE legacy path (catalog artifact missing).
        echo "  - piper (Free, Offline)"
        echo "  - macos (Built-in, macOS only)"
        echo "  - kokoro (Neural, local)"
        echo "  - elevenlabs (Cloud, API key)"
      fi
      echo ""
      echo "Switch provider with: /agent-vibes:provider switch piper"
      exit 1
    fi

    # In test mode, use the requested voice name even if not found
    VOICE_TO_SAVE="${FOUND:-$VOICE_NAME}"
    echo "$VOICE_TO_SAVE" > "$VOICE_FILE"
    echo "✅ Voice switched to: $VOICE_TO_SAVE"

    # Have the new voice introduce itself (unless silent mode)
    if [[ "$SILENT_MODE" != "true" ]] && [[ "${AGENTVIBES_TEST_MODE:-false}" != "true" ]]; then
      SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
      PLAY_TTS="$SCRIPT_DIR/play-tts.sh"
      if [ -x "$PLAY_TTS" ]; then
        "$PLAY_TTS" "Hi, I'm $VOICE_TO_SAVE. I'll be your voice assistant moving forward." "$VOICE_TO_SAVE" > /dev/null 2>&1 &
      fi

      echo ""
      echo "💡 Tip: TTS is automatic via post-response hook"
      echo "   To mute: /agent-vibes:mute | To unmute: /agent-vibes:unmute"
    fi
    ;;

  get)
    if [ -f "$VOICE_FILE" ]; then
      cat "$VOICE_FILE"
    else
      get_default_voice
    fi
    ;;

  whoami)
    echo "🎤 Current Voice Configuration"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Get active TTS provider
    PROVIDER_FILE="$CLAUDE_DIR/tts-provider.txt"
    if [[ ! -f "$PROVIDER_FILE" ]]; then
      PROVIDER_FILE="$HOME/.claude/tts-provider.txt"
    fi

    if [ -f "$PROVIDER_FILE" ]; then
      ACTIVE_PROVIDER=$(tr -d '[:space:]' < "$PROVIDER_FILE")
      if [[ "$ACTIVE_PROVIDER" == "piper" ]]; then
        echo "Provider: Piper TTS (Free, Offline)"
      elif [[ "$ACTIVE_PROVIDER" == "ssh-remote" ]]; then
        echo "Provider: Piper TTS (via SSH Remote)"
      elif [[ "$ACTIVE_PROVIDER" == "agentvibes-receiver" ]]; then
        echo "Provider: Piper TTS (via AgentVibes Receiver)"
      elif [[ "$ACTIVE_PROVIDER" == "macos" ]]; then
        echo "Provider: macOS Say (Built-in, Free)"
      elif [[ "$ACTIVE_PROVIDER" == "kokoro" ]]; then
        echo "Provider: Kokoro TTS (Neural, Local)"
      elif [[ "$ACTIVE_PROVIDER" == "elevenlabs" ]]; then
        echo "Provider: ElevenLabs (Cloud, API Key)"
      else
        echo "Provider: $ACTIVE_PROVIDER"
      fi
    else
      # Default to Piper if no provider file
      echo "Provider: Piper TTS (Free, Offline)"
    fi

    # Get current voice
    CURRENT_VOICE=$(cat "$VOICE_FILE" 2>/dev/null || get_default_voice)
    echo "Voice: $CURRENT_VOICE"

    # Get current sentiment (priority)
    if [ -f "$HOME/.claude/tts-sentiment.txt" ]; then
      SENTIMENT=$(cat "$HOME/.claude/tts-sentiment.txt")
      echo "Sentiment: $SENTIMENT (active)"

      # Also show personality if set
      if [ -f "$HOME/.claude/tts-personality.txt" ]; then
        PERSONALITY=$(cat "$HOME/.claude/tts-personality.txt")
        echo "Personality: $PERSONALITY (overridden by sentiment)"
      fi
    else
      # No sentiment, check personality
      if [ -f "$HOME/.claude/tts-personality.txt" ]; then
        PERSONALITY=$(cat "$HOME/.claude/tts-personality.txt")
        echo "Personality: $PERSONALITY (active)"
      else
        echo "Personality: normal"
      fi
    fi

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ;;

  list-simple)
    # Simple list for AI to parse and display
    # Get active provider
    PROVIDER_FILE="$CLAUDE_DIR/tts-provider.txt"
    if [[ ! -f "$PROVIDER_FILE" ]]; then
      PROVIDER_FILE="$HOME/.claude/tts-provider.txt"
    fi

    ACTIVE_PROVIDER="piper"  # default
    if [ -f "$PROVIDER_FILE" ]; then
      ACTIVE_PROVIDER=$(tr -d '[:space:]' < "$PROVIDER_FILE")
    fi

    if [[ "$ACTIVE_PROVIDER" == "piper" || "$ACTIVE_PROVIDER" == "ssh-remote" || "$ACTIVE_PROVIDER" == "agentvibes-receiver" ]]; then
      # List downloaded Piper voices
      if [[ -f "$SCRIPT_DIR/piper-voice-manager.sh" ]]; then
        source "$SCRIPT_DIR/piper-voice-manager.sh"
        VOICE_DIR=$(get_voice_storage_dir)
        for onnx_file in "$VOICE_DIR"/*.onnx; do
          if [[ -f "$onnx_file" ]]; then
            basename "$onnx_file" .onnx
          fi
        done | sort
      fi
    elif [[ "$ACTIVE_PROVIDER" == "macos" ]]; then
      # List macOS voices (voice names only)
      if [[ "$(uname -s)" == "Darwin" ]]; then
        say -v ? 2>/dev/null | awk '{print $1}' | sort
      else
        echo "(macOS voices only available on macOS)"
      fi
    elif [[ "$ACTIVE_PROVIDER" == "kokoro" ]]; then
      # Kokoro's catalog is fixed; list ALL ids from the generated Provider Catalog (SSOT).
      _load_provider_catalog
      if type catalog_list_voices >/dev/null 2>&1; then
        catalog_list_voices kokoro | sort
      else
        # FAIL-SAFE legacy path (catalog artifact missing): representative subset.
        printf '%s\n' af_heart af_bella af_nicole af_sarah af_sky \
          am_adam am_michael am_onyx am_puck \
          bf_emma bf_lily bm_george bm_daniel \
          jf_alpha zf_xiaoxiao ef_dora | sort
      fi
    elif [[ "$ACTIVE_PROVIDER" == "elevenlabs" ]]; then
      if [[ -f "$SCRIPT_DIR/elevenlabs-voices.sh" ]]; then
        # shellcheck source=/dev/null
        source "$SCRIPT_DIR/elevenlabs-voices.sh"
        elevenlabs_voice_names | sort
      fi
    elif [[ "$ACTIVE_PROVIDER" == "soprano" ]]; then
      # Soprano's catalog is a single fixed voice; list it from the generated
      # Provider Catalog (SSOT, AVI-S9.4).
      _load_provider_catalog
      if type catalog_list_voices >/dev/null 2>&1; then
        catalog_list_voices soprano
      else
        # FAIL-SAFE legacy path (catalog artifact missing).
        echo "soprano-default"
      fi
    else
      echo "(Unknown provider: $ACTIVE_PROVIDER)"
    fi
    ;;

  replay)
    # Replay recent TTS audio from history
    # Use project-local directory with same logic as play-tts.sh
    if [[ -n "$CLAUDE_PROJECT_DIR" ]]; then
      AUDIO_DIR="$CLAUDE_PROJECT_DIR/.claude/audio"
    else
      # Fallback: try to find .claude directory in current path
      CURRENT_DIR="$PWD"
      while [[ "$CURRENT_DIR" != "/" ]]; do
        if [[ -d "$CURRENT_DIR/.claude" ]]; then
          AUDIO_DIR="$CURRENT_DIR/.claude/audio"
          break
        fi
        CURRENT_DIR=$(dirname "$CURRENT_DIR")
      done
      # Final fallback to global if no project .claude found
      if [[ -z "$AUDIO_DIR" ]]; then
        AUDIO_DIR="$HOME/.claude/audio"
      fi
    fi

    # Normalize to canonical path so ls output is consistent across platforms
    # (Git Bash resolves /tmp→/c/Users/..., macOS has /var→/private/var)
    if [[ -d "$AUDIO_DIR" ]]; then
      AUDIO_DIR=$(cd "$AUDIO_DIR" && pwd -P)
    fi

    # Default to replay last audio (N=1)
    N="${2:-1}"

    # Validate N is a number
    if ! [[ "$N" =~ ^[0-9]+$ ]]; then
      echo "❌ Invalid argument. Please use a number (1-10)"
      echo "Usage: /agent-vibes:replay [N]"
      echo "  N=1 - Last audio (default)"
      echo "  N=2 - Second-to-last"
      echo "  N=3 - Third-to-last"
      exit 1
    fi

    # Check bounds
    if [[ $N -lt 1 || $N -gt 10 ]]; then
      echo "❌ Number out of range. Please choose 1-10"
      exit 1
    fi

    # Get list of audio files sorted by time (newest first)
    if [[ ! -d "$AUDIO_DIR" ]]; then
      echo "❌ No audio history found"
      echo "Audio files are stored in: $AUDIO_DIR"
      exit 1
    fi

    # Get the Nth most recent file (check all supported formats)
    AUDIO_FILE=$(ls -t "$AUDIO_DIR"/tts-*.{mp3,wav,aiff} 2>/dev/null | sed -n "${N}p")

    if [[ -z "$AUDIO_FILE" ]]; then
      TOTAL=$(ls -t "$AUDIO_DIR"/tts-*.{mp3,wav,aiff} 2>/dev/null | wc -l)
      echo "❌ Audio #$N not found in history"
      echo "Total audio files available: $TOTAL"
      exit 1
    fi

    echo "🔊 Replaying audio #$N:"
    echo "   File: $(basename "$AUDIO_FILE")"
    echo "   Path: $AUDIO_FILE"

    # Play the audio file in background (afplay for macOS, paplay/aplay/mpg123 for Linux)
    if [[ "$(uname -s)" == "Darwin" ]]; then
      afplay "$AUDIO_FILE" &
    else
      (paplay "$AUDIO_FILE" 2>/dev/null || aplay "$AUDIO_FILE" 2>/dev/null || mpg123 "$AUDIO_FILE" 2>/dev/null) &
    fi
    ;;

  sample)
    # Play a sample phrase with the specified voice (used by /agent-vibes:sample)
    SAMPLE_VOICE="${2:-}"
    if [[ -z "$SAMPLE_VOICE" ]]; then
      echo "❌ Usage: /agent-vibes:sample <voice-name>"
      echo ""
      echo "Examples:"
      echo "  /agent-vibes:sample en_US-amy-medium"
      echo "  /agent-vibes:sample Ryan"
      exit 1
    fi

    # Source provider-manager.sh first — get_active_provider and detect_routing_llm
    # are both defined there; sourcing after calling them silently produces empty values.
    source "$SCRIPT_DIR/provider-manager.sh" 2>/dev/null || true

    ACTIVE_PROVIDER=$(get_active_provider)

    # Friendly name resolution for Piper and transport providers
    case "$ACTIVE_PROVIDER" in
      piper|ssh-remote|agentvibes-receiver|termux-ssh)
        source "$SCRIPT_DIR/piper-voice-manager.sh" 2>/dev/null || true
        SAMPLE_META="$(realpath "$SCRIPT_DIR/../../.agentvibes/config/voice-metadata.json" 2>/dev/null || echo "")"
        if [[ -f "$SAMPLE_META" ]] && command -v jq >/dev/null 2>&1; then
          SAMPLE_RESOLVED=$(jq -r --arg n "$(to_lower "$SAMPLE_VOICE")" '
            .voices | to_entries[] |
            select(.key == $n or (.value.displayName | ascii_downcase) == $n) |
            .value.id
          ' "$SAMPLE_META" 2>/dev/null | head -1)
          if [[ -n "$SAMPLE_RESOLVED" ]] && [[ "$SAMPLE_RESOLVED" =~ ^[a-zA-Z0-9_.:+-]+$ ]]; then
            echo "🔍 Resolved '${SAMPLE_VOICE}' → '${SAMPLE_RESOLVED}'"
            SAMPLE_VOICE="$SAMPLE_RESOLVED"
          fi
        fi
        ;;
    esac

    # Detect routing LLM so SSH-remote setups forward audio to the receiver
    SAMPLE_LLM=$(detect_routing_llm 2>/dev/null || echo "")
    SAMPLE_LLM_ARG=()
    [[ -n "$SAMPLE_LLM" ]] && SAMPLE_LLM_ARG=(--llm "$SAMPLE_LLM")

    echo "🎤 Sampling voice: $SAMPLE_VOICE"
    "$SCRIPT_DIR/play-tts.sh" "Hi, I'm ${SAMPLE_VOICE}. How does my voice sound?" \
      "$SAMPLE_VOICE" "${SAMPLE_LLM_ARG[@]+"${SAMPLE_LLM_ARG[@]}"}"
    ;;

  *)
    echo "Usage: voice-manager.sh [list|switch|get|replay|whoami|sample] [voice_name]"
    echo ""
    echo "Commands:"
    echo "  list                    - List all available voices"
    echo "  switch <voice_name>     - Switch to a different voice"
    echo "  get                     - Get current voice name"
    echo "  replay [N]              - Replay Nth most recent audio (default: 1)"
    echo "  whoami                  - Show current voice and personality"
    echo "  sample <voice_name>     - Play sample audio with the given voice"
    exit 1
    ;;
esac

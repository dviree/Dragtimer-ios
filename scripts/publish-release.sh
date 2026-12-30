#!/bin/bash
set -euo pipefail

# A release must have a verified IPA before it is published.
ipa="${IPA_PATH:-Dragtimer.ipa}"
tag="${RELEASE_TAG:-}"
if [[ -z "$tag" ]]; then
  if [[ "${GITHUB_REF_TYPE:-}" == tag ]]; then
    tag="$GITHUB_REF_NAME"
  else
    tag="build-${GITHUB_RUN_NUMBER:?}"
  fi
fi
test -s "$ipa"
unzip -tq "$ipa"
unzip -Z1 "$ipa" | grep -Fx 'Payload/Dragtimer.app/Dragtimer' >/dev/null
test "$(basename "$ipa")" = "Dragtimer.ipa"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if ! draft="$(gh release view "$tag" --json isDraft --jq '.isDraft' 2>/dev/null)"; then
  # The release is deliberately private/draft until its asset is uploaded.
  gh release create "$tag" --target "${GITHUB_SHA:?}" \
    --title "Dragtimer $tag" \
    --notes "Native iPhone-app. IPA-filen måste signeras före installation, behåll widgettillägget i SideStore." \
    --prerelease --draft
  draft=true
fi

asset_size="$(gh release view "$tag" --json assets --jq '[.assets[] | select(.name == "Dragtimer.ipa") | .size] | first // 0')"
if [[ "$draft" == false && "$asset_size" -gt 0 ]]; then
  # Reruns must never temporarily remove an already published IPA.
  gh release download "$tag" --pattern 'Dragtimer.ipa' --dir "$work"
  unzip -tq "$work/Dragtimer.ipa"
  unzip -Z1 "$work/Dragtimer.ipa" | grep -Fx 'Payload/Dragtimer.app/Dragtimer' >/dev/null
  echo "Release $tag already has a valid IPA. Keeping the original asset."
else
  gh release upload "$tag" "$ipa" --clobber
  # Verify the exact remote asset before publishing the draft.
  gh release download "$tag" --pattern 'Dragtimer.ipa' --dir "$work"
  cmp -s "$ipa" "$work/Dragtimer.ipa"
  unzip -tq "$work/Dragtimer.ipa"
  if [[ "$draft" == true ]]; then
    gh release edit "$tag" --draft=false
  fi
fi

# Refuse to report success if the published release lacks the IPA.
[[ "$(gh release view "$tag" --json isDraft --jq '.isDraft')" == false ]]
[[ "$(gh release view "$tag" --json assets --jq '[.assets[] | select(.name == "Dragtimer.ipa" and .size > 0)] | length')" -eq 1 ]]
echo "IPA verified: https://github.com/${GITHUB_REPOSITORY:?}/releases/download/$tag/Dragtimer.ipa"

#!/bin/bash
# Release following logic. Sourced only.
# Extracted from original installer (behavior-preserving).

follow_latest_release() {
  [[ -d $HYPRSIMPLE_PATH/.git ]] || return 0

  local branch
  branch=$(git -C "$HYPRSIMPLE_PATH" symbolic-ref --quiet --short HEAD) || return 0
  [[ $branch == main ]] || return 0

  local tag
  tag=$(git -C "$HYPRSIMPLE_PATH" ls-remote --tags origin 2>/dev/null |
    sed 's|.*refs/tags/||; s|\^{}$||' | sort -u |
    awk '{ key = $0; sub(/^v/, "", key); print key "\t" $0 }' |
    sort -V | tail -1 | cut -f2) || return 0
  [[ -n $tag ]] || return 0

  git -C "$HYPRSIMPLE_PATH" fetch --quiet --force --depth 1 origin tag "$tag" 2>/dev/null || return 0
  git -C "$HYPRSIMPLE_PATH" checkout --quiet --detach "$tag" 2>/dev/null || return 0

  echo -e "${GREEN}Following releases, now on $tag.${NC}"
  echo "Run 'hyprsimple-update main' if you would rather track main."
}

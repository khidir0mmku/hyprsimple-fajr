#!/bin/bash
# Full configuration copy and user config protection. Sourced only.
# Extracted from original installer (behavior-preserving).

dir_is_empty() {
  local entry
  for entry in "$1"/* "$1"/.[!.]* "$1"/..?*; do
    [[ -e $entry || -L $entry ]] && return 1
  done
  return 0
}

install_to_canonical_path() {
  if [[ $DOTFILES_DIR = "$HYPRSIMPLE_PATH" ]]; then
    return 0
  fi

  if git -C "$DOTFILES_DIR" rev-parse HEAD &>/dev/null &&
    [[ -n $(git -C "$DOTFILES_DIR" status --porcelain) ]]; then
    echo -e "${YELLOW}Uncommitted changes in $DOTFILES_DIR will not be installed. Installing HEAD.${NC}"
    if [[ -t 0 ]]; then
      read -rp "Continue and install HEAD? (y/N) " reply
      if [[ ! $reply =~ ^[Yy]$ ]]; then
        echo -e "${RED}Aborted. Commit or stash your changes, then run this again.${NC}"
        return 1
      fi
    fi
  fi

  if [[ -e $HYPRSIMPLE_PATH ]]; then
    if [[ ! -f "$HYPRSIMPLE_PATH/install.sh" ]] && ! dir_is_empty "$HYPRSIMPLE_PATH"; then
      echo -e "${RED}$HYPRSIMPLE_PATH exists but does not look like a hyprsimple checkout.${NC}"
      echo -e "${RED}Move it aside and re-run this installer.${NC}"
      return 1
    fi
    rm -rf "$HYPRSIMPLE_PATH"
  fi

  mkdir -p "$HYPRSIMPLE_PATH"

  if git -C "$DOTFILES_DIR" rev-parse HEAD &>/dev/null; then
    git -C "$DOTFILES_DIR" archive HEAD | tar -x -C "$HYPRSIMPLE_PATH"
    cp -a "$DOTFILES_DIR/.git" "$HYPRSIMPLE_PATH/.git"
  else
    cp -a "$DOTFILES_DIR/." "$HYPRSIMPLE_PATH/"
  fi

  echo -e "${GREEN}hyprsimple installed to $HYPRSIMPLE_PATH${NC}"
}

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
}

backup_if_exists() {
  local target="$1"
  [[ -e $target || -L $target ]] || return 0
  local backup="$target.backup"
  if [[ -e $backup || -L $backup ]]; then
    backup="$target.backup.$(date +%s)"
  fi
  echo -e "${YELLOW}Backing up existing $target to $backup${NC}"
  mv "$target" "$backup"
}

install_full_config() {
  echo -e "${YELLOW}Installing hyprsimple to $HYPRSIMPLE_PATH...${NC}"
  install_to_canonical_path
  follow_latest_release
  echo ""
}

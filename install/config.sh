#!/bin/bash
# Full configuration copy, script installation, migration markers, and user config protection.
# Sourced only (requires install/common.sh and install/releases.sh).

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

  if [[ -f "$HYPRSIMPLE_PATH/bin/fajr-extras" ]]; then
    chmod +x "$HYPRSIMPLE_PATH/bin/fajr-extras"
  fi

  echo -e "${GREEN}hyprsimple installed to $HYPRSIMPLE_PATH${NC}"
}

backup_if_exists() {
  local target="$1" source="${2-}"
  [ -e "$target" ] || [ -L "$target" ] || return 0

  if [ -n "$source" ] && [ -f "$source" ] && [ -f "$target" ] && cmp -s "$source" "$target"; then
    return 0
  fi

  local backup="$target.backup"
  if [ -e "$backup" ] || [ -L "$backup" ]; then
    backup="$target.backup.$(date +%s)"
  fi

  echo -e "${YELLOW}Backing up existing $target to $backup${NC}"
  mv "$target" "$backup"
}

mark_migrations_done() {
  # A fresh install already ships every fix, so mark all migrations as done
  # and let new users skip historical migrations.
  rm -f -- "$HOME/.local/bin/hyprsimple-muslimtify.sh"
  local migration_state_dir="$HOME/.local/state/hyprsimple/migrations"
  mkdir -p "$migration_state_dir/skipped"
  local migration
  for migration in "$HYPRSIMPLE_PATH/migrations"/*.sh; do
    [[ -f $migration ]] && touch "$migration_state_dir/$(basename "$migration")"
  done
}

install_user_configs() {
  echo ""
  echo -e "${YELLOW}Copying configuration files...${NC}"
  mkdir -p "$HOME/.config"

  local item basename_item target
  for item in "$DOTFILES_DIR/.config"/*; do
    [[ -e $item ]] || continue
    basename_item=$(basename "$item")
    target="$HOME/.config/$basename_item"
    backup_if_exists "$target" "$item"

    if [ -d "$item" ]; then
      cp -r "$item" "$target"
      echo -e "${GREEN}Copied:${NC} $basename_item"
    elif [ -f "$item" ]; then
      cp "$item" "$target"
      echo -e "${GREEN}Copied:${NC} $basename_item"
    fi
  done

  echo ""
  echo -e "${YELLOW}Installing scripts to ~/.local/bin...${NC}"
  mkdir -p "$HOME/.local/bin"

  local script
  for script in "$DOTFILES_DIR/.local/bin"/*; do
    [[ -f $script ]] || continue
    target="$HOME/.local/bin/$(basename "$script")"
    backup_if_exists "$target" "$script"
    cp "$script" "$target"
    chmod +x "$target"
    echo -e "${GREEN}Copied:${NC} $(basename "$script")"
  done
  [[ -f "$HOME/.local/bin/hyprsimple-update.sh" ]] && ln -sfn "hyprsimple-update.sh" "$HOME/.local/bin/hyprsimple-update"
  [[ -f "$HOME/.local/bin/fajr-update.sh" ]] && ln -sfn "fajr-update.sh" "$HOME/.local/bin/fajr-update"

  if [ -d "$DOTFILES_DIR/.local/share" ]; then
    echo ""
    echo -e "${YELLOW}Copying .local/share assets...${NC}"
    mkdir -p "$HOME/.local/share"
    for item in "$DOTFILES_DIR/.local/share"/*; do
      [[ -e $item ]] || continue
      basename_item=$(basename "$item")
      target="$HOME/.local/share/$basename_item"
      backup_if_exists "$target" "$item"
      cp -r "$item" "$target"
      echo -e "${GREEN}Copied:${NC} .local/share/$basename_item"
    done
  fi
}

install_full_config() {
  echo -e "${YELLOW}Installing hyprsimple to $HYPRSIMPLE_PATH...${NC}"
  install_to_canonical_path
  follow_latest_release
  mark_migrations_done
  install_user_configs
  echo ""
}

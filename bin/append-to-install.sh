#!/bin/bash
# Append the Fajr post-install call to the end of install.sh if it is not already there.
# Run this once from the repository root.

set -euo pipefail

MARKER="# >>> fajr-post-install >>>"
if grep -q "$MARKER" install.sh 2>/dev/null; then
  echo "Already present."
  exit 0
fi

cat >> install.sh << 'EOF'

# >>> fajr-post-install >>>
# Hyprsimple Fajr post-install (Fileman, Fluent icons, recommended extras)
echo ""
echo -e "${YELLOW}Running Fajr post-install steps...${NC}"
if [[ -x ./bin/fajr-post-install ]]; then
  ./bin/fajr-post-install || echo -e "${YELLOW}Post-install finished with warnings.${NC}"
else
  echo -e "${YELLOW}bin/fajr-post-install not found or not executable. Run it manually.${NC}"
fi
# <<< fajr-post-install <<<
EOF

echo "Appended post-install call to install.sh"

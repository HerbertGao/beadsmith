#!/bin/bash
set -euo pipefail
SRC="${SRCROOT}/../../palettes"
DEST="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/palettes"
mkdir -p "$DEST"
for f in mard artkal_s artkal_a artkal_c artkal_m artkal_r hama hama_maxi hama_mini perler perler_caps perler_mini nabbi yant; do
  cp "${SRC}/${f}.json" "$DEST/"
done
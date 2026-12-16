#!/bin/bash

set -euo pipefail

readonly execution_root="$PROJECT_DIR"
readonly build_external="$execution_root/external"

# Index builds can remove execroot links while LLDB reads relative paths
# from debug info. Keep the debugger's links in DerivedData.
readonly lldb_root="$OBJROOT/$CONFIGURATION/bazel-lldb"
mkdir -p "$lldb_root"

link_for_lldb() {
  local link="$lldb_root/$2"
  if [[ ! "$1" -ef "$link" ]]; then
    ln -sfn "$1" "$link"
  fi
}

link_for_lldb "$BAZEL_OUT" bazel-out
link_for_lldb "$BAZEL_EXTERNAL" external
shopt -s nocasematch
for entry in "$SRCROOT"/*; do
  case "${entry##*/}" in
    bazel-*|external|__bazel_developer_dir*) continue ;;
  esac
  link_for_lldb "$entry" "${entry##*/}"
done

readonly xcode_version="${XCODE_VERSION_ACTUAL:0:2}_${XCODE_VERSION_ACTUAL:2:1}_${XCODE_VERSION_ACTUAL:3}"
readonly developer_link="__bazel_developer_dir_${xcode_version}_${XCODE_PRODUCT_BUILD_VERSION}"
link_for_lldb "$DEVELOPER_DIR" "$developer_link"

for link in "$lldb_root"/*; do
  [[ -L "$link" ]] || continue
  name="${link##*/}"
  case "$name" in
    bazel-out|external|"$developer_link") continue ;;
    __bazel_developer_dir_*) ;;
    *) [[ -e "$SRCROOT/$name" || -L "$SRCROOT/$name" ]] && continue ;;
  esac
  rm -f "$link"
done

{

# This is needed because we use the `oso_prefix_is_pwd` feature, which makes the
# paths to archives relative to the exec root.
echo "platform settings -w \"$lldb_root\""

# "Undo" `-debug-prefix-map` for breakpoints
#
# This needs to cause the files to match exactly what Xcode set for breakpoints,
# which is why we don't use `$execution_root` here. Xcode will set the path
# based on the way you opened a file. If you open a file via the Project
# navigator, or indexing (e.g. Jump to Definition), it will use the paths
# specified below.

# `bazel-out` when set from Project navigator or swiftsourcefile
echo "settings set target.source-map ./bazel-out/ \"$BAZEL_OUT\""

# Xcode SDK paths that were removed for hermiticity
echo "settings append target.source-map /PLACEHOLDER_DEVELOPER_DIR \"$DEVELOPER_DIR\""
# `external` when set from Project navigator
echo "settings append target.source-map ./external/ \"$BAZEL_EXTERNAL\""
# The swiftsourcefile path can disappear between scheme setup and LLDB startup.
escaped_external="${build_external//\\/\\\\}"
escaped_external="${escaped_external//\"/\\\"}"
printf 'script import json, os; _bazel_external = "%s"\n' "$escaped_external"
echo 'script if os.path.isdir(_bazel_external): lldb.debugger.HandleCommand("settings append target.source-map ./external/ " + json.dumps(_bazel_external, ensure_ascii=False))'

if [[ "${BAZEL_SEPARATE_INDEXBUILD_OUTPUT_BASE:-}" == "YES" ]]; then
  readonly output_base="${execution_root%/*/*}"

  readonly workspace_name="${execution_root##*/}"
  readonly index_execution_root="${output_base%/*}/indexbuild_output_base/execroot/$workspace_name"

  readonly index_bazel_out="$index_execution_root/bazel-out"
  readonly index_external="$index_execution_root/external"

  mkdir -p "$index_bazel_out"
  mkdir -p "$index_external"

  # `bazel-out` when set from indexing opened file
  echo "settings append target.source-map ./bazel-out/ \"$index_bazel_out\""
  # `external` when set from indexing opened file
  echo "settings append target.source-map ./external/ \"$index_external\""
fi

# Project files and locally resolved external repositories
#
# lldb seems to match breakpoints based on the second argument, using a simple
# prefix check that doesn't take into account the trailing slash. This means
# that we have to order the source-map settings so that the longest paths are
# first, otherwise an earlier setting can prevent a later setting from matching.
if [[ -n "${RESOLVED_REPOSITORIES:-}" ]]; then
  # `external` for local repositories when set from Project navigator,
  # and the project root
  while IFS='' read -r x; do repos+=("$x"); done < <(xargs -n1 <<< "$RESOLVED_REPOSITORIES")
  for (( i=0; i<${#repos[@]}; i+=2 )); do
    prefix="${repos[$i]}"
    path="${repos[$i+1]}"
    echo "settings append target.source-map \"$prefix/\" \"$path\""
  done
fi

# Import swift_debug_settings.py
#
# This Python module sets a stop hook, that when hit, sets the Swift debug
# settings (i.e. `target.swift-*``) for the module of the current frame. This
# fixes debugging when using `-serialize-debugging-options`.
echo "command script import \"$OBJROOT/$CONFIGURATION/swift_debug_settings.py\""

} > "$BAZEL_LLDB_INIT"

#!/bin/zsh
set -euo pipefail

script_dir="${0:A:h}"
project_dir="${script_dir:h}"
configuration="${CONFIGURATION:-release}"
signing_identity="${CODESIGN_IDENTITY:--}"
app_path="${project_dir}/dist/PatatataBrowser.app"
contents_path="${app_path}/Contents"

cd "${project_dir}"
swift build -c "${configuration}"
binary_path="$(swift build -c "${configuration}" --show-bin-path)/PatatataBrowser"

rm -rf "${app_path}"
mkdir -p "${contents_path}/MacOS" "${contents_path}/Resources"
cp "${binary_path}" "${contents_path}/MacOS/PatatataBrowser"
cp "${project_dir}/Resources/Info.plist" "${contents_path}/Info.plist"
codesign --force --sign "${signing_identity}" "${app_path}"
codesign --verify --deep --strict --verbose=2 "${app_path}"
print "Built ${app_path}"

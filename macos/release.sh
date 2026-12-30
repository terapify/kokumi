#!/bin/zsh
# Makes build/Kokumi-VERSION.zip, signed and notarized, ready to attach to a release on GitHub. It
# does not publish anything. The version comes from package.blood.
#
# Needs a "Developer ID Application" certificate in the keychain, and once:
#   xcrun notarytool store-credentials kokumi --team-id C3R388JXYS
#
# KOKUMI_SIGN    another signing identity     KOKUMI_NOTARY  another notarytool profile
set -eu
cd "${0:h}/.."
team=C3R388JXYS
profile=${KOKUMI_NOTARY:-kokumi}
export KOKUMI_SIGN=${KOKUMI_SIGN:-Developer ID Application: Terapify Network SAPI de CV ($team)}
export KOKUMI_RELEASE=1
app=build/Kokumi.app

[[ -z $(git status --porcelain) ]] || { echo "Hay cambios sin commit. El release tiene que salir de un commit." >&2; exit 1; }
# By the file and not by its name: it may have been opened with another path.
if lsof -t "$app/Contents/MacOS/kokumi" > /dev/null 2>&1; then echo "Cierra $PWD/$app antes de reemplazarla." >&2; exit 1; fi

macos/build-app.sh
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
zip=build/Kokumi-$version.zip

# Apple checks a copy. The app then carries the answer, so it opens on a Mac without internet.
ditto -c -k --keepParent "$app" build/notarize.zip
answer=$(xcrun notarytool submit build/notarize.zip --keychain-profile "$profile" --wait --timeout 30m --output-format json)
if [[ $(plutil -extract status raw - <<< "$answer") != Accepted ]]; then
    echo "Apple no aprobó la app: $answer" >&2
    xcrun notarytool log "$(plutil -extract id raw - <<< "$answer")" --keychain-profile "$profile" >&2
    exit 1
fi
xcrun stapler staple -q "$app"
spctl --assess --type execute "$app"
ditto -c -k --keepParent "$app" "$zip"
echo "Listo: $PWD/$zip, de $(git rev-parse --short HEAD)"
shasum -a 256 "$zip"

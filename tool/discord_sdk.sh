#!/bin/sh
# Puts the Discord Social SDK where the build looks for it:
#   tool/discord_sdk.sh ~/Downloads/DiscordSocialSdk-1.11.25943.zip
#
# The archive is the C++ one of Discord's developer portal, and wants Discord's
# terms accepted. Nothing of it goes in the repository: git ignores both places
# it is copied to. Only the release libraries are taken, without those
# for voice, which Flumael has no use for.
set -eu
zip=$(realpath "$1")
cd "$(dirname "$0")/.."
rm -rf discord_social_sdk
unzip -q "$zip" \
  'discord_social_sdk/bin/release/discord_partner_sdk.dll' \
  'discord_social_sdk/bin/release/arm64/discord_partner_sdk.dll' \
  'discord_social_sdk/lib/release/libdiscord_partner_sdk.so' \
  'discord_social_sdk/lib/release/libdiscord_partner_sdk.dylib' \
  'discord_social_sdk/lib/release/discord_partner_sdk.aar' \
  'discord_social_sdk/lib/release/discord_partner_sdk.xcframework/*' \
  'discord_social_sdk/License-Notices.txt'
# Shown on the licences page, as Discord's terms ask.
cp discord_social_sdk/License-Notices.txt assets/licenses/DiscordSocialSDK.txt

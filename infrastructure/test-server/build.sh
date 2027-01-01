#!/usr/bin/env bash
# Builds everything for the test server into a new folder:  build.sh <folder> <https address of the passenger website>
set -euo pipefail

to="${1:?The new folder is missing}"
site="${2:?The address of the passenger website is missing}"
cd "$(dirname "$0")/../.."
mkdir "$to" "$to/web" "$to/apps"

mvn -q -B -f backend/van-marketplace-api/pom.xml package -DskipTests
cp backend/van-marketplace-api/target/van-marketplace-api-*.jar "$to/server.jar"

pnpm install --frozen-lockfile
# The websites ask for data at their own address.
VITE_API_BASE_URL="" pnpm build
cp -R apps/passenger-web/dist "$to/web/app"
cp -R apps/owner-web/dist "$to/web/company"
cp -R apps/admin-web/dist "$to/web/admin"

# Debug builds, because the key for real releases does not exist yet. They are signed with a throwaway key of the build
# machine, so a phone wants the old app removed before a new one.
flutter pub get --enforce-lockfile
for app in passenger driver; do
  (cd "apps/$app-mobile" && flutter build apk --debug --target-platform android-arm,android-arm64 "--dart-define=API_BASE_URL=$site")
  mv "apps/$app-mobile/build/app/outputs/flutter-apk/app-debug.apk" "$to/apps/$app.apk"
  rm -rf "apps/$app-mobile/build"
done

cp -R infrastructure/test-server "$to/setup"
cp infrastructure/scripts/backup.sh "$to/setup/"
cp -R infrastructure/test-server/start "$to/start"
ln -s ../apps "$to/start/apps"

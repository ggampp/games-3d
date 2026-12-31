#!/usr/bin/env bash
# Compila o jogo e monta um APK só, para celular, tablet, Google TV e Fire TV com Fire OS:  bash android/monta.sh [release|debug]
# Precisa do SDK do Android (ANDROID_HOME ou a pasta padrão), Java 17 ou mais novo e Gradle 8.13. Sai em android/saida/.
set -euo pipefail
cd "$(dirname "$0")/.."
T=${1:-release}; V=$(node -p "require('./package.json').version")
export ANDROID_HOME=${ANDROID_HOME:-$HOME/AppData/Local/Android/Sdk}
if [ -z "${JAVA_HOME:-}" ]; then for j in "/c/Program Files/Java/jdk-21"* "/c/Program Files/Java/jdk-17"* /usr/lib/jvm/java-21* /usr/lib/jvm/java-17*; do ls "$j"/bin/java* > /dev/null 2>&1 && { export JAVA_HOME="$j"; break; }; done; fi
G=${GRADLE:-$(command -v gradle || ls -d "$HOME"/.gradle/wrapper/dists/gradle-8.13-bin/*/gradle-8.13/bin/gradle 2>/dev/null | head -1)}
[ -n "$G" ] || { echo "Falta o Gradle 8.13."; exit 1; }
# O site com que o aplicativo fala para jogar com amigos: SITE=…, ou o de site/local.env. Sem nenhum, o jogo é só de uma pessoa.
SITE=${SITE-$([ -f site/local.env ] && . site/local.env && echo "https://$ENDERECO" || true)}
[ -n "${SEM_JOGO:-}" ] || VITE_SITE="$SITE" npm run build > /dev/null
"$G" -p android "assemble${T^}" -Pversao="$V" -Psite="$SITE" -Pnumero="$(( ($(date +%s) - 1767225600) / 60 ))" --console=plain -q
mkdir -p android/saida; cp "android/app/build/outputs/apk/$T/app-$T.apk" "android/saida/ate-o-limite-$V-$T.apk"
ls -la "android/saida/ate-o-limite-$V-$T.apk"

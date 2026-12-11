#!/usr/bin/env bash
# Gera os arquivos padrão do Android (Gradle, ícones, temas) que não vão no
# repositório. Os arquivos que já existem (AndroidManifest.xml e
# MainActivity.kt, com as permissões e o canal nativo) NÃO são sobrescritos.
# Rode uma vez depois de clonar.
set -e
cd "$(dirname "$0")"
flutter create --platforms=android --org br.edu.ifgoiano --project-name coletor_plantas .
flutter pub get
echo
echo "Pronto. Agora: flutter run   (com o celular conectado)"

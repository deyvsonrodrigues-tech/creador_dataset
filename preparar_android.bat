@echo off
REM Gera os arquivos padrao do Android (Gradle, icones, temas) que nao vao no
REM repositorio. AndroidManifest.xml e MainActivity.kt NAO sao sobrescritos.
REM Rode uma vez depois de clonar.
cd /d "%~dp0"
call flutter create --platforms=android --org br.edu.ifgoiano --project-name coletor_plantas .
call flutter pub get
echo.
echo Pronto. Agora: flutter run   (com o celular conectado)

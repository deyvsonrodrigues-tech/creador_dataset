// Verificação e pedido de permissões.
//
// Armazenamento:
//  - Android 11+ (API 30+): "Acesso a todos os arquivos" (MANAGE_EXTERNAL_STORAGE),
//    necessário para gravar na pasta /dataset_plantas, fora das pastas de mídia,
//    e para continuar lendo os arquivos mesmo após reinstalar o app.
//  - Android 10 ou anterior: permissão clássica de armazenamento.

import 'package:permission_handler/permission_handler.dart';

import 'sistema.dart';

class Permissoes {
  static Future<Permission> _permissaoArmazenamento() async =>
      await Sistema.versaoSdk() >= 30
          ? Permission.manageExternalStorage
          : Permission.storage;

  static Future<bool> cameraOk() => Permission.camera.isGranted;
  static Future<bool> localizacaoOk() => Permission.locationWhenInUse.isGranted;
  static Future<bool> armazenamentoOk() async =>
      (await _permissaoArmazenamento()).isGranted;

  /// Câmera e armazenamento são obrigatórias. Localização é opcional
  /// (sem ela o indivíduo é salvo com latitude/longitude em branco).
  static Future<bool> essenciaisOk() async =>
      await cameraOk() && await armazenamentoOk();

  static Future<PermissionStatus> pedirCamera() => Permission.camera.request();
  static Future<PermissionStatus> pedirLocalizacao() =>
      Permission.locationWhenInUse.request();
  static Future<PermissionStatus> pedirArmazenamento() async =>
      (await _permissaoArmazenamento()).request();
}

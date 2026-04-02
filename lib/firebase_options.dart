import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

// Esta classe encapsula as credenciais e identificadores necessários para inicializar
// o Firebase em diferentes plataformas (Android, iOS, Web, etc).
class DefaultFirebaseOptions {
  // Resolve a configuração do Firebase com base na plataforma em que o app está rodando.
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'As configurações do Firebase não foram feitas para Linux - '
          'você pode reconfigurar via FlutterFire CLI.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions não são suportadas para esta plataforma.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA0xH6Us4IQgi-FjnuuptWjVozCQzw2t2Y',
    appId: '1:544782482335:web:012adc76ffa41762b69baa',
    messagingSenderId: '544782482335',
    projectId: 'oficinadigital-bff33',
    authDomain: 'oficinadigital-bff33.firebaseapp.com',
    storageBucket: 'oficinadigital-bff33.firebasestorage.app',
    measurementId: 'G-5T00XKBP7J',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC1fadFvJVhSZ9niMcVW4uaWCxCPYplcuM',
    appId: '1:544782482335:android:34c11dd031592f55b69baa',
    messagingSenderId: '544782482335',
    projectId: 'oficinadigital-bff33',
    storageBucket: 'oficinadigital-bff33.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAxHMS9XOdiabHRaNdvGnOcMntCa3b1ZKQ',
    appId: '1:544782482335:ios:2f4f802d766fab6ab69baa',
    messagingSenderId: '544782482335',
    projectId: 'oficinadigital-bff33',
    storageBucket: 'oficinadigital-bff33.firebasestorage.app',
    iosBundleId: 'com.example.oficinaDigital',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyAxHMS9XOdiabHRaNdvGnOcMntCa3b1ZKQ',
    appId: '1:544782482335:ios:2f4f802d766fab6ab69baa',
    messagingSenderId: '544782482335',
    projectId: 'oficinadigital-bff33',
    storageBucket: 'oficinadigital-bff33.firebasestorage.app',
    iosBundleId: 'com.example.oficinaDigital',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyA0xH6Us4IQgi-FjnuuptWjVozCQzw2t2Y',
    appId: '1:544782482335:web:f50f528f8711c0a6b69baa',
    messagingSenderId: '544782482335',
    projectId: 'oficinadigital-bff33',
    authDomain: 'oficinadigital-bff33.firebaseapp.com',
    storageBucket: 'oficinadigital-bff33.firebasestorage.app',
    measurementId: 'G-CW9EH6S3T8',
  );
}

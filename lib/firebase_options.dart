import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    return web;
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: "AIzaSyDEOPGBmfsHuvruZYte0wX6L9vLo2yDWLU",
    authDomain: 'huda-touch-firebase.firebaseapp.com',
    projectId: 'huda-touch-firebase',
    storageBucket: 'huda-touch-firebase.appspot.com',
    messagingSenderId: '468551564082',
    appId: '1:468551564082:web:37b4a7564bd47fd668f52b',
  );
}
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/nova_obra_screen.dart';
import 'screens/obra_detalhes_screen.dart';
import 'screens/user_profile_screen.dart';
import 'screens/ferramentas_inventario_screen.dart';
import 'screens/materiais_inventario_screen.dart';
import 'screens/dashboard_screen.dart';
import 'firebase_options.dart';

void main() async {
  // Garante a inicialização das bindings do Flutter antes de operações assíncronas no main.
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // A persistência offline é crítica para o uso em canteiros de obra,
  // onde a conectividade costuma ser intermitente ou inexistente.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Oficina Digital',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      // Configuração de localização essencial para formatação de datas e moedas no padrão brasileiro.
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('pt', 'BR'),
        Locale('en', ''),
      ],
      home: const AuthWrapper(),
      // Centralização de rotas para facilitar a escalabilidade e manutenção da navegação.
      routes: {
        '/obra/novo': (context) => const NovaObraScreen(),
        '/obra/detalhes': (context) => const ObraDetalhesScreen(),
        '/usuario/perfil': (context) => const UserProfileScreen(),
        '/ferramentas/inventario': (context) => const FerramentasInventarioScreen(),
        '/materiais/inventario': (context) => const MateriaisInventarioScreen(),
        '/dashboard': (context) => const DashboardScreen(),
      },
      debugShowCheckedModeBanner: false,
    );
  }
}

// AuthWrapper atua como o gatekeeper da aplicação, gerenciando o estado de sessão reativamente.
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Exibe loading apenas durante a resolução inicial do estado do stream para evitar flickers.
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }
        
        if (snapshot.hasData) {
          return const HomeScreen();
        }
        
        return const LoginScreen();
      },
    );
  }
}

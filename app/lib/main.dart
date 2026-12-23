import 'package:flutter/material.dart';
import 'package:dialogo_digital/screens/login_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  // 2. Transforma o main em uma função assíncrona
  // 3. Garante que todos os widgets do Flutter foram inicializados antes de rodar o app
  WidgetsFlutterBinding.ensureInitialized();

  // 4. Inicializa os dados de formatação de data para o nosso idioma
  await initializeDateFormatting('pt_BR', null);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Diálogo Digital',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: const LoginScreen(),
    );
  }
}

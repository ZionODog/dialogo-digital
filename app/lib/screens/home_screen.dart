import 'package:flutter/material.dart';
import 'package:dialogo_digital/core/config.dart';
import 'package:dialogo_digital/core/sessao.dart';
import 'package:dialogo_digital/screens/login_screen.dart';
import 'package:dialogo_digital/screens/options_screen.dart';

class HomeScreen extends StatelessWidget {
  final String usuarioRe;
  final String nomeUsuario;
  final String permissaoUsuario;
  final String localidadeUsuario;

  const HomeScreen({
    super.key,
    required this.nomeUsuario,
    required this.permissaoUsuario,
    required this.localidadeUsuario,
    required this.usuarioRe,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 20.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: const Icon(
                      Icons.fact_check,
                      size: 50,
                      color: corPrimaria,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Olá,',
                    style: TextStyle(fontSize: 32, color: Colors.grey[600]),
                  ),
                  Text(
                    nomeUsuario,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 48),
                  Text(
                    'Selecione uma opção:',
                    style: TextStyle(fontSize: 18, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 16),

                  // Botão DDS agora navega para a tela de opções
                  _buildActionButton(
                    label: 'DDS - Diálogo Diário de Segurança',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => OptionsScreen(
                            permissao: permissaoUsuario,
                            localidade: localidadeUsuario,
                            usuarioRe: usuarioRe,
                            tipoDialogo: 'DDS',
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Botão DSQ agora navega para a tela de opções
                  _buildActionButton(
                    label: 'DSQ - Diálogo Semanal de Qualidade',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => OptionsScreen(
                            permissao: permissaoUsuario,
                            localidade: localidadeUsuario,
                            usuarioRe: usuarioRe,
                            tipoDialogo: 'DSQ',
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                icon: const Icon(Icons.logout, color: Colors.black54, size: 30),
                onPressed: () {
                  Sessao.encerrar();
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (context) => const LoginScreen(),
                    ),
                    (Route<dynamic> route) => false,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: corPrimaria,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 4,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16)),
          const Icon(Icons.arrow_forward_ios),
        ],
      ),
    );
  }
}

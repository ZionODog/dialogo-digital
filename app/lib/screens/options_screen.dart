import 'package:flutter/material.dart';
import 'package:dialogo_digital/core/config.dart';
import 'package:dialogo_digital/core/sessao.dart';
import 'package:dialogo_digital/screens/login_screen.dart';
import 'package:dialogo_digital/screens/register_screen.dart';
import 'package:dialogo_digital/screens/reset_password_screen.dart';
import 'package:dialogo_digital/screens/add_post_screen.dart';
import 'package:dialogo_digital/screens/sign_post_screen.dart';
import 'package:dialogo_digital/screens/verify_signatures_screen.dart';

class OptionsScreen extends StatelessWidget {
  final String permissao;
  final String tipoDialogo;
  final String localidade;
  final String usuarioRe;

  const OptionsScreen({
    super.key,
    required this.permissao,
    required this.tipoDialogo,
    required this.localidade,
    required this.usuarioRe,
  });

  @override
  Widget build(BuildContext context) {
    // Lista de botões para a seção "Operações"
    final List<Widget> operacoesButtons = [];
    final String signButtonLabel = tipoDialogo == 'DDS'
        ? 'Assinar postagem do dia'
        : 'Assinar postagem da semana';

    // Botão que todos os usuários (comuns e admins) podem ver
    operacoesButtons.add(
      _buildGridButton(
        icon: Icons.edit_document,
        label: signButtonLabel,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SignPostScreen(
                permissao: permissao,
                localidadeUsuario: localidade,
                tipoDialogo: tipoDialogo,
              ),
            ),
          );
        },
      ),
    );

    // Botões que apenas admins podem ver na seção "Operações"
    if (permissao == 'admin') {
      operacoesButtons.add(
        _buildGridButton(
          icon: Icons.post_add,
          label: 'Adicionar postagem',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AddPostScreen(tipoDialogo: tipoDialogo),
              ),
            );
          },
        ),
      );

      operacoesButtons.add(
        _buildGridButton(
          icon: Icons.checklist_rtl,
          label: 'Verificar assinaturas',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    VerifySignaturesScreen(tipoDialogo: tipoDialogo),
              ),
            );
          },
        ),
      );
    }

    // Lista de botões para a seção "Gestão e Cadastros" (apenas para admins)
    final List<Widget> gestaoButtons = [
      _buildGridButton(
        icon: Icons.person_add_alt_1,
        label: 'Cadastrar usuário',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const RegisterScreen()),
          );
        },
      ),
      _buildGridButton(
        icon: Icons.lock_reset,
        label: 'Resetar senha',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const ResetPasswordScreen(),
            ),
          );
        },
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text('Opções de $tipoDialogo'),
        backgroundColor: corPrimaria,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            onPressed: () {
              Sessao.encerrar();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                (Route<dynamic> route) => false,
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Operações',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: operacoesButtons.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) => operacoesButtons[index],
            ),

            // Seção de Gestão, só aparece se for admin
            if (permissao == 'admin') ...[
              const SizedBox(height: 24),
              const Text(
                'Gestão e Cadastros',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: gestaoButtons.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, index) => gestaoButtons[index],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGridButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Card(
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: corPrimaria,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: Colors.white),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

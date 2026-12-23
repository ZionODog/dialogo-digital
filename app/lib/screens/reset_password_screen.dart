import 'package:flutter/material.dart';
import 'package:dialogo_digital/core/config.dart';
import 'package:dialogo_digital/core/sessao.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _reController = TextEditingController();
  final _novaSenhaController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  Future<void> _performReset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    const String url = '$apiUrl/reset_password';

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: Sessao.json,
        body: jsonEncode({
          're': _reController.text,
          'nova_senha': _novaSenhaController.text,
        }),
      );

      final responseData = jsonDecode(response.body);
      final message = responseData['message'];

      if (response.statusCode == 200) {
        _showFeedback(message, isError: false);
        Navigator.of(context).pop(); // Volta para a tela anterior
      } else {
        _showFeedback(message, isError: true);
      }
    } catch (e) {
      _showFeedback(
        'Erro de conexão. Verifique o servidor e a rede.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showFeedback(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Resetar Senha'),
        backgroundColor: corPrimaria,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _reController,
                decoration: const InputDecoration(labelText: 'RE do usuário'),
                validator: (value) =>
                    value!.isEmpty ? 'Campo obrigatório' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _novaSenhaController,
                decoration: const InputDecoration(labelText: 'Nova senha'),
                obscureText: true,
                validator: (value) =>
                    value!.isEmpty ? 'Campo obrigatório' : null,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isLoading ? null : _performReset,
                style: ElevatedButton.styleFrom(
                  backgroundColor: corPrimaria,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('RESETAR', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

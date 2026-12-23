import 'package:flutter/material.dart';
import 'package:dialogo_digital/core/config.dart';
import 'package:dialogo_digital/core/sessao.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _reController = TextEditingController();
  final _nomeController = TextEditingController();
  final _senhaController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  final List<String> _funcoes = ['TI', 'Auxiliar', 'Gestor', 'Supervisor'];

  String? _funcaoSelecionada;
  String? _localidadeSelecionada;

  // Variável para controlar o estado de carregamento
  bool _isLoading = false;
  Future<void> _createUser() async {
    // 1. Valida se todos os campos do formulário estão corretos
    if (!_formKey.currentState!.validate()) {
      return; // Se não estiver válido, interrompe a execução
    }

    // 2. Ativa o indicador de carregamento
    setState(() {
      _isLoading = true;
    });
    const String url = '$apiUrl/register';

    try {
      // 3. Monta o corpo (body) da requisição com os dados do formulário
      final body = jsonEncode({
        're': _reController.text,
        'nome': _nomeController.text,
        'senha': _senhaController.text,
        'funcao': _funcaoSelecionada,
        'localidade': _localidadeSelecionada,
      });

      // 4. Envia a requisição POST para a API
      final response = await http.post(
        Uri.parse(url),
        headers: Sessao.json,
        body: body,
      );

      // Decodifica a resposta JSON da API
      final responseData = jsonDecode(response.body);

      // 5. Trata a resposta da API
      if (response.statusCode == 201) {
        // 201 = Created (sucesso)
        _showFeedback(
          'Sucesso!',
          'Usuário criado com sucesso.',
          isError: false,
        );
        Navigator.of(context).pop();
      } else {
        // Mostra a mensagem de erro que veio da API
        _showFeedback('Erro', responseData['message'], isError: true);
      }
    } catch (e) {
      // Trata erros de conexão
      _showFeedback(
        'Erro de Conexão',
        'Não foi possível se conectar ao servidor. Verifique sua rede e o IP informado.',
        isError: true,
      );
    } finally {
      // 6. Desativa o indicador de carregamento, independentemente do resultado
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Função auxiliar para mostrar feedback
  void _showFeedback(String title, String message, {required bool isError}) {
    final snackBar = SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.redAccent : Colors.green,
    );
    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cadastro de Usuário'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Center(
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.person_add_alt_1,
                    size: 60,
                    color: corPrimaria,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Olá!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 24),

                  _buildTextFormField(controller: _reController, label: 'RE'),
                  const SizedBox(height: 16),
                  _buildTextFormField(
                    controller: _nomeController,
                    label: 'Nome Completo',
                  ),
                  const SizedBox(height: 16),
                  _buildTextFormField(
                    controller: _senhaController,
                    label: 'Senha',
                    isPassword: true,
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    value: _funcaoSelecionada,
                    decoration: _inputDecoration('Função'),
                    hint: const Text('Selecione a função'),
                    items: _funcoes
                        .map(
                          (String funcao) => DropdownMenuItem<String>(
                            value: funcao,
                            child: Text(funcao),
                          ),
                        )
                        .toList(),
                    onChanged: (String? newValue) =>
                        setState(() => _funcaoSelecionada = newValue),
                    validator: (value) => value == null
                        ? 'Por favor, selecione uma função'
                        : null,
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    value: _localidadeSelecionada,
                    decoration: _inputDecoration('Localidade'),
                    hint: const Text('Selecione a localidade'),
                    items: localidades
                        .map(
                          (String local) => DropdownMenuItem<String>(
                            value: local,
                            child: Text(local),
                          ),
                        )
                        .toList(),
                    onChanged: (String? newValue) =>
                        setState(() => _localidadeSelecionada = newValue),
                    validator: (value) => value == null
                        ? 'Por favor, selecione uma localidade'
                        : null,
                  ),
                  const SizedBox(height: 24),

                  // Botão que mostra o loading
                  ElevatedButton(
                    onPressed: _isLoading
                        ? null
                        : _createUser, // Desativa o botão enquanto carrega
                    style: ElevatedButton.styleFrom(
                      backgroundColor: corPrimaria,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          )
                        : const Text('CRIAR', style: TextStyle(fontSize: 16)),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextFormField({
    required TextEditingController controller,
    required String label,
    bool isPassword = false,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: isPassword,
      style: const TextStyle(color: Colors.black),
      decoration: _inputDecoration(label),
      validator: (value) =>
          value == null || value.isEmpty ? 'Este campo é obrigatório' : null,
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black54),
      border: const OutlineInputBorder(),
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: corPrimaria),
      ),
    );
  }
}

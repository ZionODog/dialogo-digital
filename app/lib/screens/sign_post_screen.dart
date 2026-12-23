import 'dart:convert';
import 'dart:typed_data';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:dialogo_digital/core/config.dart';
import 'package:dialogo_digital/core/sessao.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dio/dio.dart';
import 'package:signature/signature.dart';

class Post {
  final int id;
  final String titulo;
  final bool assinado;
  Post({required this.id, required this.titulo, required this.assinado});
}

class SignPostScreen extends StatefulWidget {
  final String permissao;
  final String localidadeUsuario;
  final String tipoDialogo;

  const SignPostScreen({
    super.key,
    required this.permissao,
    required this.localidadeUsuario,
    required this.tipoDialogo,
  });

  @override
  State<SignPostScreen> createState() => _SignPostScreenState();
}

class _SignPostScreenState extends State<SignPostScreen> {
  String? _localidadeSelecionada;
  bool _isLoading = true;
  bool _isSigning = false;
  Post? _postagemDoDia;
  String _errorMessage = "";
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: apiUrl,
      headers: Sessao.autorizacao,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );

  final SignatureController _signatureController = SignatureController(
    penStrokeWidth: 3,
    penColor: Colors.black,
    exportBackgroundColor: Colors.white,
  );

  @override
  void initState() {
    super.initState();
    if (widget.permissao == 'admin') {
      _localidadeSelecionada = localidades.first;
    } else {
      _localidadeSelecionada = widget.localidadeUsuario;
    }
    _fetchPostMetadata(_localidadeSelecionada!);
  }

  @override
  void dispose() {
    _signatureController.dispose();
    super.dispose();
  }

  Future<void> _fetchPostMetadata(String localidade) async {
    setState(() {
      _isLoading = true;
      _errorMessage = "";
      _postagemDoDia = null;
    });

    final dataFormatada = DateFormat('yyyy-MM-dd').format(DateTime.now());

    try {
      final response = await _dio.get(
        '/get_post',
        queryParameters: {
          'data': dataFormatada,
          'tipo': widget.tipoDialogo,
          'localidade': localidade,
        },
      );
      if (response.statusCode == 200) {
        final responseData = response.data;
        setState(() {
          _postagemDoDia = Post(
            id: responseData['post']['id'],
            titulo: responseData['post']['titulo'],
            assinado: responseData['post']['assinado_pelo_usuario'],
          );
        });
      }
    } on DioException catch (e) {
      if (e.response != null && e.response?.statusCode == 404) {
        setState(
          () => _errorMessage =
              e.response?.data['message'] ?? 'Nenhuma postagem encontrada.',
        );
      } else {
        setState(() => _errorMessage = "Erro de conexão ao buscar postagem.");
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _viewPost() async {
    if (_postagemDoDia == null) return;
    try {
      // O PDF abre fora do app, então a API devolve um link temporário.
      final resposta = await _dio.get('/posts/${_postagemDoDia!.id}/link');
      final uri = Uri.parse(resposta.data['url']);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showFeedback(
          'Não foi possível abrir a URL do arquivo.',
          isError: true,
        );
      }
    } catch (e) {
      _showFeedback('Erro ao tentar abrir o arquivo: $e', isError: true);
    }
  }

  Future<void> _signDialogue() async {
    if (_signatureController.isEmpty) {
      _showFeedback("Por favor, forneça sua assinatura.", isError: true);
      return;
    }
    if (_postagemDoDia == null) return;

    setState(() => _isSigning = true);

    try {
      final Uint8List? signatureBytes = await _signatureController.toPngBytes();
      if (signatureBytes == null) {
        throw Exception("Não foi possível gerar a imagem da assinatura.");
      }
      final String base64Signature = base64Encode(signatureBytes);

      final response = await _dio.post(
        '/add_signature',
        data: {
          'postagem_id': _postagemDoDia!.id,
          'assinatura_base64': base64Signature,
        },
      );

      if (response.statusCode == 201) {
        _showFeedback("Assinatura registrada com sucesso!", isError: false);
        Navigator.of(context).pop();
      } else {
        _showFeedback(
          response.data['message'] ?? 'Erro ao salvar assinatura.',
          isError: true,
        );
      }
    } on DioException catch (e) {
      _showFeedback(
        e.response?.data['message'] ?? "Erro de conexão ao assinar.",
        isError: true,
      );
    } catch (e) {
      _showFeedback("Erro inesperado ao assinar: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isSigning = false);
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
    final bool jaAssinou = _postagemDoDia?.assinado ?? false;
    final bool canSign = _postagemDoDia != null && !_isLoading && !jaAssinou;

    return Scaffold(
      appBar: AppBar(
        title: Text('Assinar ${widget.tipoDialogo}'),
        backgroundColor: corPrimaria,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: const Icon(Icons.fact_check, size: 50, color: corPrimaria),
            ),
            const SizedBox(height: 24),
            const Text('Data:', style: TextStyle(fontWeight: FontWeight.bold)),
            TextField(
              enabled: false,
              decoration: InputDecoration(
                hintText: DateFormat(
                  'dd \'de\' MMMM \'de\' yyyy',
                  'pt_BR',
                ).format(DateTime.now()),
              ),
            ),
            const SizedBox(height: 16),
            Visibility(
              visible: widget.permissao == 'admin',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Localidade:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  DropdownButtonFormField<String>(
                    value: _localidadeSelecionada,
                    items: localidades
                        .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                        .toList(),
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() => _localidadeSelecionada = newValue);
                        _fetchPostMetadata(newValue);
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            const Text(
              'Postagem do Dia:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 4,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                constraints: const BoxConstraints(minHeight: 150),
                child: Center(
                  child: _isLoading
                      ? const CircularProgressIndicator()
                      : _postagemDoDia != null
                      ? _buildPostDetails(_postagemDoDia!)
                      : Text(
                          _errorMessage,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.center,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // --- NOVO CAMPO DE ASSINATURA ---
            if (canSign) ...[
              const Text(
                'Sua Assinatura:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Signature(
                  controller: _signatureController,
                  height: 150,
                  backgroundColor: Colors.grey[200]!,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => _signatureController.clear(),
                    child: const Text("Limpar"),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],

            // --- BOTÃO DE ASSINAR FINAL ---
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (canSign && !_isSigning) ? _signDialogue : null,
                style:
                    ElevatedButton.styleFrom(
                      backgroundColor: corPrimaria,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ).copyWith(
                      backgroundColor: WidgetStateProperty.resolveWith<Color>((
                        states,
                      ) {
                        if (states.contains(WidgetState.disabled))
                          return Colors.grey;
                        return corPrimaria;
                      }),
                    ),
                child: _isSigning
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : Text(
                        jaAssinou ? 'Já assinado' : 'Assinar Diálogo',
                        style: const TextStyle(fontSize: 18),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostDetails(Post post) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tema:', style: TextStyle(color: Colors.grey[600])),
        Text(
          post.titulo,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          icon: const Icon(Icons.open_in_new),
          label: const Text('Verificar Postagem'),
          onPressed: _viewPost,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ],
    );
  }
}

import 'dart:convert';

import 'package:dialogo_digital/core/config.dart';
import 'package:dialogo_digital/core/sessao.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class AddPostScreen extends StatefulWidget {
  final String tipoDialogo;

  const AddPostScreen({super.key, required this.tipoDialogo});

  @override
  State<AddPostScreen> createState() => _AddPostScreenState();
}

class _AddPostScreenState extends State<AddPostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  String _localidade = localidades.first;
  DateTime _data = DateTime.now();
  PlatformFile? _arquivo;
  bool _enviando = false;

  @override
  void dispose() {
    _tituloController.dispose();
    super.dispose();
  }

  Future<void> _escolherArquivo() async {
    final resultado = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (resultado != null && mounted) {
      setState(() => _arquivo = resultado.files.single);
    }
  }

  Future<void> _escolherData() async {
    final hoje = DateTime.now();
    final data = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: hoje.subtract(const Duration(days: 30)),
      lastDate: hoje.add(const Duration(days: 365)),
    );
    if (data != null && mounted) setState(() => _data = data);
  }

  Future<void> _enviar() async {
    if (!_formKey.currentState!.validate()) return;
    final bytes = _arquivo?.bytes;
    if (bytes == null) {
      _avisar('Escolha um arquivo PDF.', erro: true);
      return;
    }
    setState(() => _enviando = true);
    try {
      final requisicao =
          http.MultipartRequest('POST', Uri.parse('$apiUrl/add_post'))
            ..headers.addAll(Sessao.autorizacao)
            ..fields.addAll({
              'data_postagem': DateFormat('yyyy-MM-dd').format(_data),
              'titulo': _tituloController.text,
              'tipo_dialogo': widget.tipoDialogo,
              'localidade': _localidade,
            })
            ..files.add(
              http.MultipartFile.fromBytes(
                'arquivo',
                bytes,
                filename: _arquivo!.name,
              ),
            );
      final resposta = await http.Response.fromStream(
        await requisicao.send().timeout(const Duration(seconds: 60)),
      );
      final sucesso = resposta.statusCode == 201;
      _avisar(jsonDecode(resposta.body)['message'], erro: !sucesso);
      if (sucesso && mounted) Navigator.of(context).pop();
    } catch (_) {
      _avisar('Não foi possível enviar a postagem.', erro: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _avisar(String mensagem, {required bool erro}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        backgroundColor: erro ? Colors.redAccent : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Adicionar ${widget.tipoDialogo}'),
        backgroundColor: corPrimaria,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _tituloController,
                decoration: const InputDecoration(
                  labelText: 'Tema',
                  border: OutlineInputBorder(),
                ),
                validator: (valor) => valor == null || valor.trim().isEmpty
                    ? 'Campo obrigatório'
                    : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _localidade,
                decoration: const InputDecoration(
                  labelText: 'Localidade',
                  border: OutlineInputBorder(),
                ),
                items: localidades
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (valor) {
                  if (valor != null) setState(() => _localidade = valor);
                },
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _escolherData,
                icon: const Icon(Icons.calendar_today),
                label: Text(DateFormat('dd/MM/yyyy').format(_data)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _escolherArquivo,
                icon: const Icon(Icons.picture_as_pdf),
                label: Text(_arquivo?.name ?? 'Escolher PDF'),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _enviando ? null : _enviar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: corPrimaria,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: Text(_enviando ? 'Enviando...' : 'Publicar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

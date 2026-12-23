import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:dialogo_digital/core/config.dart';
import 'package:dialogo_digital/core/sessao.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class SignatureStatus {
  final String re;
  final String nome;
  final bool assinado;

  /// False quando o lacre não confere: o registro foi alterado no banco.
  final bool integra;
  SignatureStatus({
    required this.re,
    required this.nome,
    required this.assinado,
    required this.integra,
  });
}

class VerifySignaturesScreen extends StatefulWidget {
  final String tipoDialogo;
  const VerifySignaturesScreen({super.key, required this.tipoDialogo});

  @override
  State<VerifySignaturesScreen> createState() => _VerifySignaturesScreenState();
}

class _VerifySignaturesScreenState extends State<VerifySignaturesScreen> {
  String? _localidadeSelecionada;
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  List<SignatureStatus> _signatureList = [];
  String? _postTitle;
  String _message = "Selecione a localidade e a data para buscar.";
  final Color _checkColor = const Color(0xFFF5CF27); // A cor amarela do check

  @override
  void initState() {
    super.initState();
    _localidadeSelecionada = localidades.first;
    _fetchSignatures(); // Busca para a data de hoje ao iniciar
  }

  Future<void> _pickDate() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (pickedDate != null && pickedDate != _selectedDate) {
      setState(() => _selectedDate = pickedDate);
      _fetchSignatures();
    }
  }

  Future<void> _fetchSignatures() async {
    if (_localidadeSelecionada == null) return;
    setState(() {
      _isLoading = true;
      _signatureList = [];
      _postTitle = null;
      _message = "";
    });

    final dataFormatada = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final uri = Uri.parse('$apiUrl/verify_signatures').replace(
      queryParameters: {
        'data': dataFormatada,
        'tipo': widget.tipoDialogo,
        'localidade': _localidadeSelecionada!,
      },
    );

    try {
      final response = await http
          .get(uri, headers: Sessao.autorizacao)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final List<dynamic> assinaturasJson = responseData['assinaturas'];
        setState(() {
          _signatureList = assinaturasJson
              .map(
                (json) => SignatureStatus(
                  re: json['re'],
                  nome: json['nome'],
                  assinado: json['assinado'],
                  integra: json['integra'] != false,
                ),
              )
              .toList();
          _postTitle = responseData['post_info']['titulo'];
        });
      } else {
        final responseData = jsonDecode(response.body);
        setState(() => _message = responseData['message']);
      }
    } catch (e) {
      setState(() => _message = "Erro de conexão ao buscar assinaturas.");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Verificar Assinaturas ${widget.tipoDialogo}'),
        backgroundColor: corPrimaria,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // --- FILTROS ---
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _localidadeSelecionada,
                    decoration: InputDecoration(
                      labelText: 'Localidade',
                      border: OutlineInputBorder(),
                    ),
                    items: localidades
                        .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                        .toList(),
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() => _localidadeSelecionada = newValue);
                        _fetchSignatures(); // Busca ao mudar a localidade
                      }
                    },
                  ),
                ),
                const SizedBox(width: 16),
                IconButton(
                  icon: Icon(Icons.calendar_today, color: Colors.grey[700]),
                  onPressed: _pickDate,
                ),
              ],
            ),
            const Divider(height: 32),

            // --- RESULTADO ---
            if (_postTitle != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Text(
                  "Tema: $_postTitle",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
            Expanded(
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(color: corPrimaria))
                  : _signatureList.isNotEmpty
                  ? ListView.builder(
                      itemCount: _signatureList.length,
                      itemBuilder: (context, index) {
                        final item = _signatureList[index];
                        return Card(
                          elevation: 2,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            title: Text(
                              item.nome,
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                            subtitle: Text(
                              item.integra
                                  ? 'RE: ${item.re}'
                                  : 'RE: ${item.re} | Assinatura adulterada',
                            ),
                            trailing: item.assinado
                                ? Icon(
                                    Icons.check_circle,
                                    color: _checkColor,
                                    size: 30,
                                  )
                                : Icon(
                                    Icons.radio_button_unchecked,
                                    color: Colors.grey[400],
                                    size: 30,
                                  ),
                          ),
                        );
                      },
                    )
                  : Center(
                      child: Text(
                        _message,
                        style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                        textAlign: TextAlign.center,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

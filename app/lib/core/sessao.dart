/// Token da sessão, só em memória: fechar o app encerra a sessão.
class Sessao {
  static String? _token;

  static void iniciar(String token) => _token = token;
  static void encerrar() => _token = null;

  static Map<String, String> get autorizacao => {
    if (_token != null) 'Authorization': 'Bearer $_token',
  };

  static Map<String, String> get json => {
    'Content-Type': 'application/json',
    ...autorizacao,
  };
}

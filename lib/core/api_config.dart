class ApiConfig {
  static const String baseUrl = 'https://krb-python-h1md.vercel.app';
  
  // You can also add other API-related configurations here
  static const Duration timeout = Duration(seconds: 30);
  static const bool debugEnabled = true;

  // Helper to get formatted URL (in case we need to change how it is constructed)
  static Uri buildUri(String path, [Map<String, dynamic>? queryParameters]) {
    final uri = Uri.parse('$baseUrl$path');
    if (queryParameters != null) {
      return uri.replace(queryParameters: queryParameters.map((key, value) => MapEntry(key, value.toString())));
    }
    return uri;
  }
}

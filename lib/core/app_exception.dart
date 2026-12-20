/// Domain-level error that is safe to show to the user (Arabic message).
class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

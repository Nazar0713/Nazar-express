/// Pure validation rules shared by the order UI and unit tests.
/// Database RPCs enforce the same rules again; client validation is not a security boundary.
bool isValidDeliveryCode(String? value) {
  final code = value?.trim() ?? '';
  return RegExp(r'^[0-9]{4}$').hasMatch(code);
}

bool isValidCancellationReason(String? value) {
  final reason = value?.trim() ?? '';
  final length = reason.runes.length;
  return length >= 5 && length <= 300;
}

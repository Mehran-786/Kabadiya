// Form validators shared by every screen. Each returns an error text, or null when the value is fine.
class Validators {
  static String? required(String? v, String message) => (v ?? '').trim().isEmpty ? message : null;

  static String? minLength(String? v, int length, String message) => (v ?? '').trim().length < length ? message : null;

  // A money amount greater than zero (and not absurdly large).
  static String? amount(String? v, {double max = 10000000}) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null) return 'Enter the amount';
    if (n <= 0) return 'Amount must be greater than zero';
    if (n > max) return 'Amount is too large';
    return null;
  }

  // Rate in Rs per kg (bids and new materials).
  static String? rate(String? v) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null) return 'Enter rate';
    if (n < 0.01 || n > 1000000) return 'Invalid rate';
    return null;
  }

  // Pakistani mobile wallet number: 03XXXXXXXXX.
  static String? mobileAccount(String? v) {
    final text = (v ?? '').replaceAll(' ', '');
    return RegExp(r'^03[0-9]{9}$').hasMatch(text) ? null : 'Enter the 11 digit number, like 03001234567';
  }

  // Bank account number or IBAN: 8 to 34 letters/digits.
  static String? bankAccount(String? v) {
    final text = (v ?? '').replaceAll(' ', '');
    return RegExp(r'^[A-Za-z0-9]{8,34}$').hasMatch(text) ? null : 'Enter a valid account number or IBAN';
  }
}

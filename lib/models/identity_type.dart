/// Supported identity document types accepted at Pos Security.
enum IdentityType {
  ktp('KTP'),
  sim('SIM'),
  paspor('Paspor'),
  kitas('KITAS / KITAP'),
  idCard('ID Card Perusahaan'),
  kartuPelajar('Kartu Pelajar / Mahasiswa'),
  lainnya('Tanda Pengenal Lainnya');

  const IdentityType(this.label);

  final String label;

  String get value => name;

  String displayLabel([String? customLabel]) {
    if (this == IdentityType.lainnya &&
        customLabel != null &&
        customLabel.trim().isNotEmpty) {
      return customLabel.trim();
    }
    return label;
  }

  static IdentityType fromString(String? raw) {
    return switch (raw) {
      'sim' => IdentityType.sim,
      'paspor' => IdentityType.paspor,
      'kitas' => IdentityType.kitas,
      'idCard' => IdentityType.idCard,
      'kartuPelajar' => IdentityType.kartuPelajar,
      'lainnya' => IdentityType.lainnya,
      _ => IdentityType.ktp,
    };
  }
}

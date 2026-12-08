import 'dart:math';
import 'package:flutter/material.dart';
import '../data/mock_data.dart';
import '../models/tb_models.dart';

enum _RegInputMode { nikApi, scanKtp, manual }

class PatientRegistrationModal extends StatefulWidget {
  final List<KecamatanData> kecamatanList;
  final List<KelurahanData> kelurahanList;
  final List<FaskesData> faskesList;
  final List<HospitalPatientRecord> hospitalApiDatabase;
  final String defaultFacilityId;
  final Function(CaseRecord, PatientProfile, int latensiMs) onRegistered;

  const PatientRegistrationModal({
    super.key,
    required this.kecamatanList,
    required this.kelurahanList,
    required this.faskesList,
    required this.hospitalApiDatabase,
    required this.defaultFacilityId,
    required this.onRegistered,
  });

  @override
  State<PatientRegistrationModal> createState() =>
      _PatientRegistrationModalState();
}

class _PatientRegistrationModalState extends State<PatientRegistrationModal> {
  final _formKey = GlobalKey<FormState>();

  _RegInputMode _mode = _RegInputMode.nikApi;
  bool _isSearchingApi = false;
  HospitalPatientRecord? _matchedHospitalRecord;
  String? _apiFeedbackMessage;
  bool _apiFound = false;

  final _nikController = TextEditingController();
  final _namaController = TextEditingController();
  final _usiaController = TextEditingController(text: '34');
  final _beratController = TextEditingController(text: '54.0');
  final _btaController = TextEditingController(
    text: 'TCM MTB Detected / RIF Sensitif',
  );
  final _pmoNamaController = TextEditingController(text: 'Keluarga Pasien');
  final _pmoKontakController = TextEditingController(text: '0812-0000-0000');
  final _catatanController = TextEditingController(
    text: 'Pasien baru terdaftar di Poli DOTS RSUD Dr. H. Abdul Moeloek.',
  );

  late String _selectedKecamatanId;
  late String _selectedKelurahan;
  late String _selectedFaskesId;
  String _jenisKelamin = 'L';
  CaseStatus _selectedStatus = CaseStatus.pengobatanIntensif;
  String _selectedInitialRegimen = 'Kombipak OAT Kategori 1 (4FDC)';

  @override
  void initState() {
    super.initState();
    _selectedKecamatanId = widget.kecamatanList.first.id;
    _selectedKelurahan = widget.kecamatanList.first.daftarKelurahan.first;
    final hasDefault =
        widget.faskesList.any((f) => f.id == widget.defaultFacilityId);
    _selectedFaskesId = hasDefault
        ? widget.defaultFacilityId
        : widget.faskesList.first.id;
  }

  @override
  void dispose() {
    _nikController.dispose();
    _namaController.dispose();
    _usiaController.dispose();
    _beratController.dispose();
    _btaController.dispose();
    _pmoNamaController.dispose();
    _pmoKontakController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  void _updateKelurahanForKecamatan(String kecId) {
    final kec = widget.kecamatanList.firstWhere((k) => k.id == kecId);
    _selectedKelurahan = kec.daftarKelurahan.first;
  }

  Future<void> _lookupNikFromHospitalApi([String? overrideNik]) async {
    final nik = (overrideNik ?? _nikController.text).trim();
    if (nik.isEmpty) {
      setState(() {
        _apiFeedbackMessage = 'Masukkan 16 digit NIK terlebih dahulu.';
        _apiFound = false;
        _matchedHospitalRecord = null;
      });
      return;
    }

    if (overrideNik != null) {
      _nikController.text = overrideNik;
    }

    setState(() {
      _isSearchingApi = true;
      _apiFeedbackMessage = null;
    });

    await Future.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    final matches = widget.hospitalApiDatabase.where((r) => r.nik == nik);
    if (matches.isNotEmpty) {
      final record = matches.first;
      setState(() {
        _isSearchingApi = false;
        _apiFound = true;
        _matchedHospitalRecord = record;
        _apiFeedbackMessage =
            'Data ditemukan di API SIMRS RSUD Dr. H. Abdul Moeloek (${record.noRm}). Seluruh data demografis diisi otomatis!';
        _namaController.text = record.namaLengkap;
        _usiaController.text = '${record.usia}';
        _jenisKelamin = record.jenisKelamin;
        _selectedKecamatanId = record.kecamatanId;
        _selectedKelurahan = record.kelurahanNama;
        _beratController.text = '${record.beratBadanKg}';
        _pmoKontakController.text = record.noTelepon;
        _catatanController.text = record.riwayatKlinis;
      });
    } else {
      setState(() {
        _isSearchingApi = false;
        _apiFound = false;
        _matchedHospitalRecord = null;
        _apiFeedbackMessage =
            'NIK $nik belum terdaftar di database SIMRS RSUD Abdul Moeloek. Silakan lengkapi data pasien secara manual.';
      });
    }
  }

  Future<void> _simulateKtpScan({
    required String nik,
    required String nama,
    required String jk,
    required int usia,
    required String kecId,
    required String kelNama,
  }) async {
    setState(() {
      _isSearchingApi = true;
      _apiFeedbackMessage = 'Memindai e-KTP (Simulasi OCR)...';
    });

    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    _nikController.text = nik;
    await _lookupNikFromHospitalApi(nik);
    if (!mounted) return;

    // Jika tidak ditemukan di SIMRS, tetap isi dari hasil OCR KTP
    if (!_apiFound) {
      setState(() {
        _namaController.text = nama;
        _jenisKelamin = jk;
        _usiaController.text = '$usia';
        _selectedKecamatanId = kecId;
        _selectedKelurahan = kelNama;
        _apiFeedbackMessage =
            'OCR KTP berhasil membaca data NIK $nik ($nama). Belum ada di SIMRS RSUD, data KTP diisikan ke formulir.';
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final stopwatch = Stopwatch()..start();
    final now = DateTime.now();
    final patientId = 'patient_${now.millisecondsSinceEpoch}';
    final kodeKasus = 'TBC-BDL-${now.year}-${100 + Random().nextInt(899)}';
    final nikRaw = _nikController.text.trim();
    final nikMasked = nikRaw.isNotEmpty
        ? MockDataRepository.maskNik(nikRaw)
        : '187101******${1000 + Random().nextInt(8999)}';

    final kelMatch = widget.kelurahanList.where(
      (k) =>
          k.kecamatanId == _selectedKecamatanId &&
          k.nama.toLowerCase() == _selectedKelurahan.toLowerCase(),
    );
    final kelId = kelMatch.isNotEmpty ? kelMatch.first.id : 'kel_default';

    final usia = int.tryParse(_usiaController.text.trim()) ?? 30;
    final berat = double.tryParse(_beratController.text.trim()) ?? 52.0;

    final newCase = CaseRecord(
      id: 'case_${now.millisecondsSinceEpoch}',
      kodeKasus: kodeKasus,
      patientId: patientId,
      kecamatanId: _selectedKecamatanId,
      kelurahanId: kelId,
      kelurahan: _selectedKelurahan,
      usia: usia,
      jenisKelamin: _jenisKelamin,
      status: _selectedStatus,
      tanggalDiagnosis: now,
      faskesId: _selectedFaskesId,
      catatan: _catatanController.text.trim(),
    );

    final schedules = <MedicationSchedule>[
      MedicationSchedule(
        id: 'med_${now.millisecondsSinceEpoch}_1',
        patientId: patientId,
        medicineName: _selectedInitialRegimen,
        dosage: _selectedInitialRegimen.contains('2FDC')
            ? '3 Tablet (3x Seminggu)'
            : '4 Tablet Sekaligus (Dosis Harian)',
        instruction: 'Diminum pagi hari 1 jam sebelum sarapan dengan air putih.',
        timeSlot: '06:30 WIB (Pagi)',
        phase: _selectedStatus == CaseStatus.pengobatanLanjutan
            ? 'Fase Lanjutan'
            : 'Fase Intensif',
        totalDays: _selectedStatus == CaseStatus.pengobatanLanjutan ? 120 : 60,
        currentDay: 1,
        isTakenToday: false,
      ),
      MedicationSchedule(
        id: 'med_${now.millisecondsSinceEpoch}_2',
        patientId: patientId,
        medicineName: 'Vitamin B6 (Piridoksin)',
        dosage: '1 Tablet (10 mg)',
        instruction: 'Diminum bersamaan untuk mencegah neuropati perifer.',
        timeSlot: '06:30 WIB (Pagi)',
        phase: 'Suplemen Pendukung',
        totalDays: 60,
        currentDay: 1,
        isTakenToday: false,
      ),
    ];

    final newPatient = PatientProfile(
      id: patientId,
      kodePasien: kodeKasus,
      namaLengkap: _namaController.text.trim(),
      nikMasked: nikMasked,
      nikFull: nikRaw.isNotEmpty ? nikRaw : null,
      noRm: _matchedHospitalRecord?.noRm ??
          'RM-RSAM-${now.year}-${1000 + Random().nextInt(8999)}',
      usia: usia,
      jenisKelamin: _jenisKelamin,
      kecamatanId: _selectedKecamatanId,
      kelurahanId: kelId,
      kelurahanNama: _selectedKelurahan,
      facilityId: _selectedFaskesId,
      status: _selectedStatus,
      tanggalMulai: now,
      beratBadanKg: berat,
      hasilBtaAwal: _btaController.text.trim(),
      pmoNama: _pmoNamaController.text.trim(),
      pmoKontak: _pmoKontakController.text.trim(),
      medicationSchedules: schedules,
    );

    final latensi = stopwatch.elapsedMilliseconds + 45 + Random().nextInt(65);
    widget.onRegistered(newCase, newPatient, latensi);
    Navigator.of(context).pop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF047857),
        behavior: SnackBarBehavior.floating,
        content: Row(
          children: [
            const Icon(Icons.bolt, color: Colors.amberAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Pasien ${newPatient.namaLengkap} ($kodeKasus) disimpan! Peta & daftar diperbarui ($latensi ms).',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kec = widget.kecamatanList.firstWhere(
      (k) => k.id == _selectedKecamatanId,
      orElse: () => widget.kecamatanList.first,
    );

    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF334155)),
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 740),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.person_add_alt_1_rounded,
                            color: Color(0xFF34D399),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Registrasi Pasien TB • SIMRS RSUD Abdul Moeloek',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white60),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Pangkas alur input dengan penarikan data otomatis via NIK atau Scan e-KTP dari API SIMRS.',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                ),
                const SizedBox(height: 12),

                // Mode selector
                Row(
                  children: [
                    _modeButton(
                      mode: _RegInputMode.nikApi,
                      icon: Icons.badge_outlined,
                      label: 'Cek NIK (API RS)',
                    ),
                    const SizedBox(width: 8),
                    _modeButton(
                      mode: _RegInputMode.scanKtp,
                      icon: Icons.document_scanner_outlined,
                      label: 'Scan KTP (OCR)',
                    ),
                    const SizedBox(width: 8),
                    _modeButton(
                      mode: _RegInputMode.manual,
                      icon: Icons.edit_note_rounded,
                      label: 'Input Manual',
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (_mode == _RegInputMode.nikApi) _buildNikApiSection(),
                if (_mode == _RegInputMode.scanKtp) _buildScanKtpSection(),

                if (_apiFeedbackMessage != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (_apiFound
                              ? const Color(0xFF10B981)
                              : const Color(0xFFF59E0B))
                          .withAlpha(28),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _apiFound
                            ? const Color(0xFF10B981)
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _apiFound
                              ? Icons.check_circle_outline
                              : Icons.info_outline,
                          color: _apiFound
                              ? const Color(0xFF34D399)
                              : const Color(0xFFFBBF24),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _apiFeedbackMessage!,
                            style: TextStyle(
                              color: _apiFound
                                  ? const Color(0xFF6EE7B7)
                                  : const Color(0xFFFDE68A),
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const Divider(color: Color(0xFF334155), height: 24),

                // Form data pasien
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _buildTextField(
                        label: 'Nama Lengkap Pasien:',
                        controller: _namaController,
                        hint: 'Contoh: Rizky Pratama',
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Nama wajib diisi'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: _buildTextField(
                        label: 'NIK (16 Digit):',
                        controller: _nikController,
                        hint: '1871xxxxxxxxxxxx',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: _buildTextField(
                        label: 'Usia (Th):',
                        controller: _usiaController,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Jenis Kelamin:',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<String>(
                            initialValue: _jenisKelamin,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                            decoration: _inputDecoration(),
                            items: const [
                              DropdownMenuItem(
                                value: 'L',
                                child: Text('Laki-laki (L)'),
                              ),
                              DropdownMenuItem(
                                value: 'P',
                                child: Text('Perempuan (P)'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _jenisKelamin = val);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildTextField(
                        label: 'Berat Badan (kg):',
                        controller: _beratController,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kecamatan Domisili:',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedKecamatanId,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                            decoration: _inputDecoration(),
                            items: widget.kecamatanList
                                .map(
                                  (k) => DropdownMenuItem(
                                    value: k.id,
                                    child: Text(
                                      k.nama,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedKecamatanId = val;
                                  _updateKelurahanForKecamatan(val);
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kelurahan:',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<String>(
                            initialValue: kec.daftarKelurahan
                                    .contains(_selectedKelurahan)
                                ? _selectedKelurahan
                                : kec.daftarKelurahan.first,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                            decoration: _inputDecoration(),
                            items: kec.daftarKelurahan
                                .map(
                                  (kel) => DropdownMenuItem(
                                    value: kel,
                                    child: Text(
                                      kel,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedKelurahan = val);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                const Text(
                  'Faskes Penemu / Penanggung Jawab:',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
                const SizedBox(height: 4),
                DropdownButtonFormField<String>(
                  initialValue: _selectedFaskesId,
                  dropdownColor: const Color(0xFF1E293B),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: _inputDecoration(),
                  items: widget.faskesList
                      .map(
                        (f) => DropdownMenuItem(
                          value: f.id,
                          child: Text(
                            f.nama,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedFaskesId = val);
                  },
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Status Pengobatan TB:',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<CaseStatus>(
                            initialValue: _selectedStatus,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                            decoration: _inputDecoration(),
                            items: CaseStatus.values
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedStatus = val);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Regimen Obat OAT Awal:',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedInitialRegimen,
                            dropdownColor: const Color(0xFF1E293B),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                            ),
                            decoration: _inputDecoration(),
                            items: const [
                              DropdownMenuItem(
                                value: 'Kombipak OAT Kategori 1 (4FDC)',
                                child: Text('OAT Kat. 1 (4FDC)'),
                              ),
                              DropdownMenuItem(
                                value: 'OAT Kategori 1 Lanjutan (2FDC)',
                                child: Text('OAT Kat. 1 Lanjutan (2FDC)'),
                              ),
                              DropdownMenuItem(
                                value: 'OAT Anak KDT (RHZ)',
                                child: Text('OAT Anak KDT (RHZ)'),
                              ),
                              DropdownMenuItem(
                                value: 'Regimen TB RO (Levofloxacin + Bedaquiline)',
                                child: Text('Regimen TB RO'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedInitialRegimen = val);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                _buildTextField(
                  label: 'Hasil Pemeriksaan Awal (BTA / TCM):',
                  controller: _btaController,
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: _buildTextField(
                        label: 'Nama PMO:',
                        controller: _pmoNamaController,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildTextField(
                        label: 'Kontak PMO:',
                        controller: _pmoKontakController,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                _buildTextField(
                  label: 'Catatan Klinis / Surveilans:',
                  controller: _catatanController,
                  maxLines: 2,
                ),
                const SizedBox(height: 18),

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Batal',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _submit,
                      icon: const Icon(Icons.save_rounded, size: 16),
                      label: const Text(
                        'Simpan Pasien & Siarkan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeButton({
    required _RegInputMode mode,
    required IconData icon,
    required String label,
  }) {
    final selected = _mode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _mode = mode),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFF0284C7).withAlpha(55)
                : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? const Color(0xFF38BDF8)
                  : const Color(0xFF334155),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? const Color(0xFF38BDF8) : Colors.white60,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : Colors.white70,
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNikApiSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withAlpha(150),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tarik Data Pasien dari API SIMRS RSUD Abdul Moeloek:',
            style: TextStyle(
              color: Color(0xFF38BDF8),
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nikController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: _inputDecoration(hint: 'Masukkan 16 digit NIK'),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                ),
                onPressed:
                    _isSearchingApi ? null : () => _lookupNikFromHospitalApi(),
                icon: _isSearchingApi
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_download_outlined, size: 16),
                label: const Text('Cek API RS', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Contoh NIK terdaftar di SIMRS (klik untuk uji cepat):',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 9.5),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.hospitalApiDatabase.take(4).map((rec) {
              return ActionChip(
                backgroundColor: const Color(0xFF0F172A),
                side: const BorderSide(color: Color(0xFF334155)),
                label: Text(
                  '${rec.nik} (${rec.namaLengkap.split(' ').first})',
                  style: const TextStyle(color: Colors.white70, fontSize: 9.5),
                ),
                onPressed: () => _lookupNikFromHospitalApi(rec.nik),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildScanKtpSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withAlpha(150),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF0284C7).withAlpha(120)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.qr_code_scanner_rounded,
                color: Color(0xFF38BDF8),
                size: 18,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Simulasi Scan e-KTP (OCR → Cek API SIMRS)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_isSearchingApi)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Pilih simulasi kartu e-KTP pasien di bawah ini untuk memindai NIK & mencocokkan otomatis dengan database RSUD Abdul Moeloek:',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: const Color(0xFF34D399),
                  side: const BorderSide(color: Color(0xFF10B981)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onPressed: () => _simulateKtpScan(
                  nik: '1871041011820005',
                  nama: 'Hendra Gunawan',
                  jk: 'L',
                  usia: 44,
                  kecId: 'kec_whl',
                  kelNama: 'Way Halim Permai',
                ),
                icon: const Icon(Icons.credit_card, size: 14),
                label: const Text(
                  'Scan KTP: Hendra G. (Ada di SIMRS)',
                  style: TextStyle(fontSize: 10),
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: const Color(0xFFFBBF24),
                  side: const BorderSide(color: Color(0xFFF59E0B)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onPressed: () => _simulateKtpScan(
                  nik: '1871065502930009',
                  nama: 'Ratna Sari Dewi',
                  jk: 'P',
                  usia: 33,
                  kecId: 'kec_tkp',
                  kelNama: 'Durian Payung',
                ),
                icon: const Icon(Icons.credit_card, size: 14),
                label: const Text(
                  'Scan KTP: Ratna S. (Pasien Baru Non-SIMRS)',
                  style: TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    String? hint,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 4),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          style: const TextStyle(color: Colors.white, fontSize: 12),
          decoration: _inputDecoration(hint: hint),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({String? hint}) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      filled: true,
      fillColor: const Color(0xFF1E293B),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF334155)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF334155)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF38BDF8)),
      ),
    );
  }
}

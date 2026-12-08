import 'package:flutter/material.dart';
import '../models/tb_models.dart';
import '../widgets/interactive_gis_map.dart';
import '../widgets/stats_and_charts.dart';
import '../widgets/case_simulation_modal.dart';
import '../widgets/research_reference_modal.dart';

class AdminView extends StatefulWidget {
  final UserAccount currentUser;
  final List<UserAccount> userList;
  final List<AuditLogEntry> auditLogs;
  final List<KecamatanData> kecamatanList;
  final List<KelurahanData> kelurahanList;
  final List<FaskesData> faskesList;
  final List<CaseRecord> caseRecords;
  final List<PatientProfile> patientList;
  final List<HospitalPatientRecord> hospitalApiDatabase;
  final RealTimeUpdateLog? latestLog;
  final KecamatanData? selectedKecamatan;
  final Function(KecamatanData?) onSelectKecamatan;
  final Function(FaskesData) onSelectFaskes;
  final Function(CaseRecord, int) onAddCase;
  final Function(CaseRecord, PatientProfile, int) onAddPatientAndCase;
  final Function(UserAccount) onAddUser;
  final Function(UserAccount) onUpdateUser;
  final Function(UserAccount) onDeleteUser;
  final VoidCallback onLogout;

  const AdminView({
    super.key,
    required this.currentUser,
    required this.userList,
    required this.auditLogs,
    required this.kecamatanList,
    this.kelurahanList = const [],
    required this.faskesList,
    required this.caseRecords,
    required this.patientList,
    required this.hospitalApiDatabase,
    required this.latestLog,
    required this.selectedKecamatan,
    required this.onSelectKecamatan,
    required this.onSelectFaskes,
    required this.onAddCase,
    required this.onAddPatientAndCase,
    required this.onAddUser,
    required this.onUpdateUser,
    required this.onDeleteUser,
    required this.onLogout,
  });

  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> with TickerProviderStateMixin {
  late TabController _tabController;
  late TabController _mobileTabController;
  String _userSearchQuery = '';
  UserRole? _userRoleFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _mobileTabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _mobileTabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobileWidth = constraints.maxWidth < 900;

        if (isMobileWidth) {
          return _buildMobileAdminView();
        }

        return _buildDesktopAdminView();
      },
    );
  }

  Widget _buildDesktopAdminView() {
    return Scaffold(
      backgroundColor: const Color(0xFF090E1A),
      body: Column(
        children: [
          _buildAdminHeader(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Kolom Kiri: Peta Spasial Bertingkat
                  Expanded(
                    flex: 6,
                    child: InteractiveGisMap(
                      kecamatanList: widget.kecamatanList,
                      kelurahanList: widget.kelurahanList,
                      faskesList: widget.faskesList,
                      patientList: widget.patientList,
                      caseRecords: widget.caseRecords,
                      selectedKecamatan: widget.selectedKecamatan,
                      onSelectKecamatan: widget.onSelectKecamatan,
                      onSelectFaskes: widget.onSelectFaskes,
                      isCompact: false,
                      isPublicGuest: widget.currentUser.id == 'guest_user',
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Kolom Kanan: Tab Statistik, Kasus Terdata, Faskes
                  Expanded(
                    flex: 4,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF1E293B)),
                      ),
                      child: Column(
                        children: [
                          Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFF1E293B),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(16),
                              ),
                            ),
                            child: TabBar(
                              controller: _tabController,
                              indicatorColor: const Color(0xFF38BDF8),
                              indicatorWeight: 3,
                              labelColor: const Color(0xFF38BDF8),
                              unselectedLabelColor: Colors.grey.shade400,
                              labelStyle: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                              tabs: const [
                                Tab(
                                  icon: Icon(Icons.analytics, size: 16),
                                  text: 'Statistik',
                                ),
                                Tab(
                                  icon: Icon(Icons.table_chart, size: 16),
                                  text: 'Data Kasus',
                                ),
                                Tab(
                                  icon: Icon(Icons.local_hospital, size: 16),
                                  text: 'Faskes',
                                ),
                                Tab(
                                  icon: Icon(Icons.manage_accounts, size: 16),
                                  text: 'Akun',
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: TabBarView(
                              controller: _tabController,
                              children: [
                                SingleChildScrollView(
                                  padding: const EdgeInsets.all(14),
                                  child: RepaintBoundary(
                                    child: StatsAndCharts(
                                      kecamatanList: widget.kecamatanList,
                                      caseRecords: widget.caseRecords,
                                      latestLog: widget.latestLog,
                                      isCompact: false,
                                    ),
                                  ),
                                ),
                                _buildCaseTableTab(),
                                _buildFaskesListTab(),
                                _buildUserManagementTab(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileAdminView() {
    return Scaffold(
      backgroundColor: const Color(0xFF090E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        titleSpacing: 12,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.admin_panel_settings,
                  color: Color(0xFF38BDF8),
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  widget.currentUser.fullName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Text(
              'Admin / Pengelola Program Dinkes Bandar Lampung',
              style: TextStyle(color: Colors.grey, fontSize: 9.5),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Log Audit Aktivitas',
            icon: const Icon(
              Icons.history_rounded,
              color: Color(0xFFFBBF24),
              size: 18,
            ),
            onPressed: _showAuditLogDialog,
          ),
          IconButton(
            tooltip: 'Penelitian Terdahulu',
            icon: const Icon(
              Icons.menu_book,
              color: Color(0xFF38BDF8),
              size: 18,
            ),
            onPressed: () => showDialog(
              context: context,
              builder: (ctx) => const ResearchReferenceModal(),
            ),
          ),
          IconButton(
            tooltip: 'Simulasi Kasus (+)',
            icon: const Icon(
              Icons.add_location_alt,
              color: Color(0xFF34D399),
              size: 20,
            ),
            onPressed: () => _openSimulationDialog(),
          ),
          IconButton(
            tooltip: 'Keluar (Logout)',
            icon: const Icon(Icons.logout, color: Color(0xFFF87171), size: 18),
            onPressed: widget.onLogout,
          ),
        ],
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _mobileTabController,
          children: [
            InteractiveGisMap(
              kecamatanList: widget.kecamatanList,
              kelurahanList: widget.kelurahanList,
              faskesList: widget.faskesList,
              patientList: widget.patientList,
              caseRecords: widget.caseRecords,
              selectedKecamatan: widget.selectedKecamatan,
              onSelectKecamatan: widget.onSelectKecamatan,
              onSelectFaskes: widget.onSelectFaskes,
              isCompact: true,
              isPublicGuest: widget.currentUser.id == 'guest_user',
            ),
            SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: RepaintBoundary(
                child: StatsAndCharts(
                  kecamatanList: widget.kecamatanList,
                  caseRecords: widget.caseRecords,
                  latestLog: widget.latestLog,
                  isCompact: true,
                ),
              ),
            ),
            _buildCaseTableTab(),
            _buildFaskesListTab(),
            _buildUserManagementTab(),
          ],
        ),
      ),
      bottomNavigationBar: Material(
        color: const Color(0xFF0F172A),
        child: TabBar(
          controller: _mobileTabController,
          indicatorColor: const Color(0xFF38BDF8),
          labelColor: const Color(0xFF38BDF8),
          unselectedLabelColor: Colors.grey.shade500,
          labelStyle: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
          tabs: const [
            Tab(icon: Icon(Icons.map, size: 19), text: 'Peta'),
            Tab(icon: Icon(Icons.analytics, size: 19), text: 'Statistik'),
            Tab(icon: Icon(Icons.table_chart, size: 19), text: 'Kasus'),
            Tab(icon: Icon(Icons.local_hospital, size: 19), text: 'Faskes'),
            Tab(icon: Icon(Icons.manage_accounts, size: 19), text: 'Akun'),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF0284C7).withAlpha(46),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF0284C7)),
            ),
            child: const Icon(
              Icons.admin_panel_settings_rounded,
              color: Color(0xFF38BDF8),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    widget.currentUser.fullName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withAlpha(40),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: const Color(0xFF38BDF8),
                        width: 0.8,
                      ),
                    ),
                    child: const Text(
                      'ADMIN / PENGELOLA DINKES',
                      style: TextStyle(
                        color: Color(0xFF38BDF8),
                        fontSize: 9.0,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              const Text(
                'Pemetaan Bertingkat (Kota → Kecamatan → Kelurahan) • Data Agregat & Privasi Medis',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5),
              ),
            ],
          ),
          const Spacer(),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFFBBF24),
              side: const BorderSide(color: Color(0xFFD97706)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: _showAuditLogDialog,
            icon: const Icon(Icons.history_rounded, size: 15),
            label: Text(
              'Log Audit (${widget.auditLogs.length})',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF38BDF8),
              side: const BorderSide(color: Color(0xFF0284C7)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => showDialog(
              context: context,
              builder: (ctx) => const ResearchReferenceModal(),
            ),
            icon: const Icon(Icons.menu_book, size: 15),
            label: const Text(
              'Penelitian Terdahulu',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: _openSimulationDialog,
            icon: const Icon(Icons.add_location_alt, size: 16),
            label: const Text(
              '+ Input Kasus Simulasi',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Keluar (Logout)',
            icon: const Icon(Icons.logout, color: Color(0xFFF87171), size: 20),
            onPressed: widget.onLogout,
          ),
        ],
      ),
    );
  }

  Widget _buildCaseTableTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          color: const Color(0xFF1E293B),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Data Kasus De-Identifikasi (${widget.caseRecords.length} Data)',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text(
                'Standar Privasi UU PDP',
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 10,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: widget.caseRecords.length,
            separatorBuilder: (ctx, i) =>
                const Divider(color: Colors.blueGrey, height: 12),
            itemBuilder: (context, index) {
              final item = widget.caseRecords[index];
              final kec = widget.kecamatanList.firstWhere(
                (k) => k.id == item.kecamatanId,
                orElse: () => widget.kecamatanList.first,
              );

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.shade900,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#${index + 1}',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              item.kodeKasus,
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.status.label,
                                  style: TextStyle(
                                    color: _statusColor(item.status),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (item.patientId != null) ...[
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () =>
                                        _showPatientDetail(item.patientId!),
                                    child: const Icon(
                                      Icons.visibility,
                                      color: Color(0xFF38BDF8),
                                      size: 14,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Kec. ${kec.nama} • Kel. ${item.kelurahan}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Usia ${item.usia} th (${item.jenisKelamin}) • Tanggal: ${item.tanggalDiagnosis.day}/${item.tanggalDiagnosis.month}/${item.tanggalDiagnosis.year}',
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 9.5,
                          ),
                        ),
                        if (item.catatan.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              item.catatan,
                              style: const TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 9.5,
                                fontStyle: FontStyle.italic,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  void _showPatientDetail(String patientId) {
    final matches = widget.patientList.where((p) => p.id == patientId);
    final patient = matches.isEmpty ? null : matches.first;
    if (patient == null) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        title: Text(
          patient.namaLengkap,
          style: const TextStyle(color: Colors.white, fontSize: 15),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('Kode pasien', patient.kodePasien),
              _detailRow('NIK', patient.nikMasked),
              _detailRow(
                'Usia / Jenis kelamin',
                '${patient.usia} tahun / ${patient.jenisKelamin}',
              ),
              _detailRow('Domisili', 'Kel. ${patient.kelurahanNama}'),
              _detailRow('Status terapi', patient.status.label),
              _detailRow('Hasil pemeriksaan', patient.hasilBtaAwal),
              _detailRow('Faskes', _facilityName(patient.facilityId)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  String _facilityName(String facilityId) {
    for (final facility in widget.faskesList) {
      if (facility.id == facilityId) return facility.nama;
    }
    return facilityId;
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        '$label: $value',
        style: const TextStyle(color: Colors.white70, fontSize: 11),
      ),
    );
  }

  Widget _buildFaskesListTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: widget.faskesList.length,
      itemBuilder: (context, index) {
        final f = widget.faskesList[index];
        final isRS = f.tipe.contains('Rumah Sakit');

        return Card(
          color: const Color(0xFF1E293B),
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: Color(0xFF334155)),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isRS
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF0284C7),
              child: Icon(
                isRS ? Icons.local_hospital : Icons.medical_services,
                color: Colors.white,
                size: 16,
              ),
            ),
            title: Text(
              f.nama,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 11.5,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 2),
                Text(
                  f.alamat,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Kontak: ${f.kontak} • Fasilitas: ${f.hasTCM ? "TCM GeneXpert Aktif" : "Mikroskopis BTA"}',
                  style: TextStyle(
                    color: f.hasTCM
                        ? const Color(0xFF34D399)
                        : Colors.grey.shade400,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildUserManagementTab() {
    final isGuest = widget.currentUser.id == 'guest_user';
    if (isGuest) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, color: Color(0xFFF59E0B), size: 42),
              SizedBox(height: 12),
              Text(
                'Mode Tamu (Publik)',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Manajemen akun dan peran hanya dapat diakses oleh Admin terautentikasi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 11.5),
              ),
            ],
          ),
        ),
      );
    }

    final filteredUsers = widget.userList.where((u) {
      if (_userRoleFilter != null && u.role != _userRoleFilter) return false;
      if (_userSearchQuery.isNotEmpty) {
        final q = _userSearchQuery.toLowerCase();
        return u.fullName.toLowerCase().contains(q) ||
            u.username.toLowerCase().contains(q) ||
            (u.facilityName?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          color: const Color(0xFF1E293B),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: TextField(
                        onChanged: (val) =>
                            setState(() => _userSearchQuery = val),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Cari nama, username, faskes...',
                          hintStyle: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 11,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Color(0xFF64748B),
                            size: 16,
                          ),
                          filled: true,
                          fillColor: const Color(0xFF0F172A),
                          contentPadding: EdgeInsets.zero,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () => _showAddOrEditUserDialog(),
                    icon: const Icon(Icons.person_add, size: 15),
                    label: const Text(
                      'Tambah',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _roleFilterChip(null, 'Semua (${widget.userList.length})'),
                    const SizedBox(width: 6),
                    _roleFilterChip(UserRole.admin, 'Admin'),
                    const SizedBox(width: 6),
                    _roleFilterChip(UserRole.petugas, 'Petugas Faskes'),
                    const SizedBox(width: 6),
                    _roleFilterChip(UserRole.pasien, 'Pasien TB'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filteredUsers.isEmpty
              ? const Center(
                  child: Text(
                    'Tidak ada akun sesuai filter.',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: filteredUsers.length,
                  itemBuilder: (context, index) {
                    final u = filteredUsers[index];
                    final isSelf = u.id == widget.currentUser.id;
                    final badgeColor = _roleColor(u.role);

                    return Card(
                      color: const Color(0xFF1E293B),
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: const BorderSide(color: Color(0xFF334155)),
                      ),
                      child: ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: badgeColor.withAlpha(40),
                          child: Icon(
                            _roleIcon(u.role),
                            color: badgeColor,
                            size: 16,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                u.fullName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withAlpha(35),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                u.role.name.toUpperCase(),
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              'User: ${u.username} • Pass: ${u.password}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontFamily: 'monospace',
                              ),
                            ),
                            if (u.facilityName != null)
                              Text(
                                u.facilityName!,
                                style: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 9.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit Akun',
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: Color(0xFF38BDF8),
                                size: 17,
                              ),
                              onPressed: () =>
                                  _showAddOrEditUserDialog(existing: u),
                            ),
                            IconButton(
                              tooltip: isSelf
                                  ? 'Tidak bisa menghapus akun aktif'
                                  : 'Hapus Akun',
                              icon: Icon(
                                Icons.delete_outline,
                                color: isSelf
                                    ? Colors.grey.shade600
                                    : const Color(0xFFF87171),
                                size: 17,
                              ),
                              onPressed:
                                  isSelf ? null : () => _confirmDeleteUser(u),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _roleFilterChip(UserRole? role, String label) {
    final selected = _userRoleFilter == role;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : Colors.white70,
          fontSize: 10,
        ),
      ),
      selected: selected,
      selectedColor: const Color(0xFF0284C7),
      backgroundColor: const Color(0xFF0F172A),
      onSelected: (_) => setState(() => _userRoleFilter = role),
    );
  }

  Color _roleColor(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return const Color(0xFF38BDF8);
      case UserRole.petugas:
        return const Color(0xFF34D399);
      case UserRole.pasien:
        return const Color(0xFFF59E0B);
    }
  }

  IconData _roleIcon(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return Icons.admin_panel_settings;
      case UserRole.petugas:
        return Icons.medical_services;
      case UserRole.pasien:
        return Icons.person;
    }
  }

  void _showAddOrEditUserDialog({UserAccount? existing}) {
    final formKey = GlobalKey<FormState>();
    final fullNameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final usernameCtrl = TextEditingController(text: existing?.username ?? '');
    final passwordCtrl = TextEditingController(text: existing?.password ?? '');
    UserRole selectedRole = existing?.role ?? UserRole.petugas;
    String selectedFacilityId =
        existing?.facilityId ?? 'faskes_rsud_abdul_moeloek';
    String? selectedPatientId = existing?.patientId ??
        (widget.patientList.isNotEmpty ? widget.patientList.first.id : null);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF0F172A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: Text(
              existing == null ? 'Tambah Akun Pengguna Baru' : 'Edit Akun Pengguna',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SizedBox(
              width: 420,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _userField(
                        'Nama Lengkap:',
                        fullNameCtrl,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Nama lengkap wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      _userField(
                        'Username (untuk Login):',
                        usernameCtrl,
                        validator: (v) {
                          final val = v?.trim() ?? '';
                          if (val.isEmpty) return 'Username wajib diisi';
                          final duplicate = widget.userList.any(
                            (u) =>
                                u.username.toLowerCase() == val.toLowerCase() &&
                                u.id != existing?.id,
                          );
                          if (duplicate) return 'Username sudah digunakan';
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      _userField(
                        'Password:',
                        passwordCtrl,
                        validator: (v) => (v == null || v.trim().length < 4)
                            ? 'Minimal 4 karakter'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Peran (Role RBAC):',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<UserRole>(
                        initialValue: selectedRole,
                        dropdownColor: const Color(0xFF1E293B),
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                        decoration: _userInputDeco(),
                        items: UserRole.values
                            .map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text(r.title),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDlgState(() => selectedRole = val);
                          }
                        },
                      ),
                      if (selectedRole != UserRole.admin) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Fasilitas Kesehatan:',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        const SizedBox(height: 4),
                        DropdownButtonFormField<String>(
                          initialValue: widget.faskesList.any(
                                  (f) => f.id == selectedFacilityId)
                              ? selectedFacilityId
                              : widget.faskesList.first.id,
                          dropdownColor: const Color(0xFF1E293B),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                          decoration: _userInputDeco(),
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
                            if (val != null) {
                              setDlgState(() => selectedFacilityId = val);
                            }
                          },
                        ),
                      ],
                      if (selectedRole == UserRole.pasien &&
                          widget.patientList.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Tautkan ke Profil Pasien TB:',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        const SizedBox(height: 4),
                        DropdownButtonFormField<String>(
                          initialValue: widget.patientList.any(
                                  (p) => p.id == selectedPatientId)
                              ? selectedPatientId
                              : widget.patientList.first.id,
                          dropdownColor: const Color(0xFF1E293B),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                          decoration: _userInputDeco(),
                          items: widget.patientList
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text(
                                    '${p.namaLengkap} (${p.kodePasien})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDlgState(() => selectedPatientId = val);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Batal', style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                ),
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  final faskesName = selectedRole == UserRole.admin
                      ? 'RSUD Dr. H. Abdul Moeloek & Dinkes Bandar Lampung'
                      : _facilityName(selectedFacilityId);
                  final account = UserAccount(
                    id: existing?.id ??
                        'user_${DateTime.now().microsecondsSinceEpoch}',
                    username: usernameCtrl.text.trim(),
                    password: passwordCtrl.text.trim(),
                    fullName: fullNameCtrl.text.trim(),
                    role: selectedRole,
                    facilityId: selectedRole == UserRole.admin
                        ? null
                        : selectedFacilityId,
                    facilityName: faskesName,
                    patientId:
                        selectedRole == UserRole.pasien ? selectedPatientId : null,
                  );

                  if (existing == null) {
                    widget.onAddUser(account);
                  } else {
                    widget.onUpdateUser(account);
                  }
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF059669),
                      content: Text(
                        existing == null
                            ? 'Akun "${account.username}" ditambahkan & siap digunakan untuk login!'
                            : 'Akun "${account.username}" diperbarui.',
                      ),
                    ),
                  );
                },
                child: Text(
                  existing == null ? 'Buat Akun' : 'Simpan',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteUser(UserAccount user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Hapus Akun Pengguna?',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Akun "${user.fullName}" (@${user.username}) tidak akan bisa login lagi selama aplikasi berjalan.',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () {
              widget.onDeleteUser(user);
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFFDC2626),
                  content: Text('Akun "${user.username}" dihapus.'),
                ),
              );
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAuditLogDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            const Icon(Icons.history_rounded, color: Color(0xFFFBBF24)),
            const SizedBox(width: 8),
            Text(
              'Log Audit Aktivitas (${widget.auditLogs.length})',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          height: 380,
          child: ListView.separated(
            itemCount: widget.auditLogs.length,
            separatorBuilder: (_, __) => const Divider(color: Color(0xFF1E293B)),
            itemBuilder: (context, index) {
              final log = widget.auditLogs[index];
              final timeStr =
                  '${log.timestamp.hour.toString().padLeft(2, '0')}:${log.timestamp.minute.toString().padLeft(2, '0')}:${log.timestamp.second.toString().padLeft(2, '0')}';
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        log.action,
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '$timeStr • ${log.actorUsername} (${log.actorRole})',
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  log.detail,
                  style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup', style: TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    );
  }

  Widget _userField(
    String label,
    TextEditingController controller, {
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
          validator: validator,
          style: const TextStyle(color: Colors.white, fontSize: 12),
          decoration: _userInputDeco(),
        ),
      ],
    );
  }

  InputDecoration _userInputDeco() {
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      filled: true,
      fillColor: const Color(0xFF1E293B),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF334155)),
      ),
    );
  }

  void _openSimulationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => CaseSimulationModal(
        kecamatanList: widget.kecamatanList,
        faskesList: widget.faskesList,
        onCaseAdded: widget.onAddCase,
      ),
    );
  }

  Color _statusColor(CaseStatus status) {
    switch (status) {
      case CaseStatus.pengobatanIntensif:
        return Colors.blueAccent;
      case CaseStatus.pengobatanLanjutan:
        return Colors.tealAccent;
      case CaseStatus.sembuh:
        return Colors.greenAccent;
      case CaseStatus.putusObat:
        return Colors.amberAccent;
      case CaseStatus.meninggal:
        return Colors.redAccent;
    }
  }
}

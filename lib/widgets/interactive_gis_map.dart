import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/tb_models.dart';

enum MapDrillLevel { kota, kecamatan, kelurahan }

class InteractiveGisMap extends StatefulWidget {
  final List<KecamatanData> kecamatanList;
  final List<KelurahanData> kelurahanList;
  final List<FaskesData> faskesList;
  final List<PatientProfile> patientList;
  final List<CaseRecord> caseRecords;
  final KecamatanData? selectedKecamatan;
  final Function(KecamatanData?) onSelectKecamatan;
  final Function(FaskesData) onSelectFaskes;
  final bool isCompact;
  final bool isPublicGuest;

  const InteractiveGisMap({
    super.key,
    required this.kecamatanList,
    this.kelurahanList = const [],
    required this.faskesList,
    this.patientList = const [],
    this.caseRecords = const [],
    required this.selectedKecamatan,
    required this.onSelectKecamatan,
    required this.onSelectFaskes,
    this.isCompact = false,
    this.isPublicGuest = false,
  });

  @override
  State<InteractiveGisMap> createState() => _InteractiveGisMapState();
}

class _InteractiveGisMapState extends State<InteractiveGisMap> {
  final TransformationController _transformController =
      TransformationController();
  bool _showFaskesMarkers = true;
  bool _isLegendExpanded = false;

  // State Drill-Down Pemetaan Bertingkat: Kota -> Kecamatan -> Kelurahan/Desa
  MapDrillLevel _drillLevel = MapDrillLevel.kota;
  KecamatanData? _activeKecamatan;
  KelurahanData? _activeKelurahan;

  static const double mapCanvasWidth = 1000.0;
  static const double mapCanvasHeight = 900.0;

  bool _hasInitialCentered = false;

  // Cache centroid poligon agar tidak dihitung ulang tiap frame
  static final Map<String, Offset> _centroidCache = {
    for (final entry in _districtPolygons.entries)
      entry.key: _computeCentroid(entry.value),
  };

  static Offset _computeCentroid(List<Offset> points) {
    double sumX = 0;
    double sumY = 0;
    for (final p in points) {
      sumX += p.dx;
      sumY += p.dy;
    }
    return Offset(sumX / points.length, sumY / points.length);
  }

  @override
  void initState() {
    super.initState();
    if (widget.selectedKecamatan != null) {
      _activeKecamatan = widget.selectedKecamatan;
      _drillLevel = MapDrillLevel.kecamatan;
    }
  }

  @override
  void didUpdateWidget(covariant InteractiveGisMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedKecamatan != null &&
        widget.selectedKecamatan != _activeKecamatan) {
      _activeKecamatan = widget.selectedKecamatan;
      _drillLevel = MapDrillLevel.kecamatan;
      _activeKelurahan = null;
    } else if (widget.selectedKecamatan == null && _activeKecamatan != null) {
      _drillLevel = MapDrillLevel.kota;
      _activeKecamatan = null;
      _activeKelurahan = null;
    }
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _centerAndFitMap(
    Size viewportSize, {
    Offset? targetCentroid,
    double zoomFactor = 1.0,
  }) {
    if (viewportSize.width <= 0 || viewportSize.height <= 0) return;

    final scaleX = viewportSize.width / mapCanvasWidth;
    final scaleY = viewportSize.height / mapCanvasHeight;
    double scale =
        (scaleX < scaleY ? scaleX : scaleY) * (widget.isCompact ? 1.05 : 0.94);
    scale *= zoomFactor;

    final double dx;
    final double dy;
    if (targetCentroid != null) {
      dx = (viewportSize.width / 2) - (targetCentroid.dx * scale);
      dy = (viewportSize.height / 2) - (targetCentroid.dy * scale);
    } else {
      dx = (viewportSize.width - (mapCanvasWidth * scale)) / 2;
      dy = (viewportSize.height - (mapCanvasHeight * scale)) / 2;
    }

    final matrix = Matrix4.identity()..setTranslationRaw(dx, dy, 0.0);
    _transformController.value = matrix.scaledByDouble(scale, scale, 1.0, 1.0);
  }

  void _drillDownToKecamatan(KecamatanData kec, Size viewportSize) {
    setState(() {
      _activeKecamatan = kec;
      _drillLevel = MapDrillLevel.kecamatan;
      _activeKelurahan = null;
    });
    widget.onSelectKecamatan(kec);

    final centroid = _centroidCache[kec.id];
    if (centroid != null) {
      _centerAndFitMap(viewportSize, targetCentroid: centroid, zoomFactor: 2.2);
    }
  }

  void _drillDownToKelurahan(KelurahanData kel) {
    setState(() {
      _activeKelurahan = kel;
      _drillLevel = MapDrillLevel.kelurahan;
    });
  }

  void _drillUpToKecamatan() {
    setState(() {
      _activeKelurahan = null;
      _drillLevel = MapDrillLevel.kecamatan;
    });
  }

  void _drillUpToKota(Size viewportSize) {
    setState(() {
      _drillLevel = MapDrillLevel.kota;
      _activeKecamatan = null;
      _activeKelurahan = null;
    });
    widget.onSelectKecamatan(null);
    _centerAndFitMap(viewportSize);
  }

  void _zoomIn() {
    _transformController.value =
        _transformController.value.scaledByDouble(1.25, 1.25, 1.0, 1.0);
  }

  void _zoomOut() {
    _transformController.value =
        _transformController.value.scaledByDouble(0.8, 0.8, 1.0, 1.0);
  }

  List<KelurahanData> _resolveKelurahanForKecamatan(KecamatanData kec) {
    final live =
        widget.kelurahanList.where((k) => k.kecamatanId == kec.id).toList();
    if (live.isNotEmpty) return live;

    // Fallback proporsional bila kelurahan belum terdata di master
    final count = kec.daftarKelurahan.isEmpty ? 1 : kec.daftarKelurahan.length;
    return kec.daftarKelurahan.map((name) {
      return KelurahanData(
        id: 'kel_${name.toLowerCase().replaceAll(' ', '_')}',
        nama: name,
        kecamatanId: kec.id,
        jumlahKasus: (kec.jumlahKasus / count).round(),
        jumlahPenduduk: (kec.jumlahPenduduk / count).round(),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final kecById = {for (final k in widget.kecamatanList) k.id: k};
    final faskesById = {for (final f in widget.faskesList) f.id: f};

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        final isSmallScreen = constraints.maxWidth < 680;

        if (!_hasInitialCentered &&
            viewportSize.width > 0 &&
            viewportSize.height > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _centerAndFitMap(viewportSize);
              _hasInitialCentered = true;
            }
          });
        }

        final activeKelurahanList = _activeKecamatan != null
            ? _resolveKelurahanForKecamatan(_activeKecamatan!)
            : const <KelurahanData>[];

        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.isCompact ? 0 : 14),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF070C17),
              border: widget.isCompact
                  ? null
                  : Border.all(color: const Color(0xFF1E293B)),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                InteractiveViewer(
                  transformationController: _transformController,
                  minScale: 0.25,
                  maxScale: 6.0,
                  boundaryMargin: const EdgeInsets.all(2400),
                  constrained: false,
                  child: SizedBox(
                    width: mapCanvasWidth,
                    height: mapCanvasHeight,
                    child: Stack(
                      children: [
                        // 1. Basemap Laut & Grid (di-cache via RepaintBoundary)
                        const RepaintBoundary(
                          child: CustomPaint(
                            size: Size(mapCanvasWidth, mapCanvasHeight),
                            painter: _BandarLampungBasemapPainter(),
                          ),
                        ),

                        // 2. Seluruh 20 Poligon Kecamatan dalam 1 CustomPainter
                        RepaintBoundary(
                          child: CustomPaint(
                            size: const Size(mapCanvasWidth, mapCanvasHeight),
                            painter: _AllDistrictsPainter(
                              polygons: _districtPolygons,
                              kecById: kecById,
                              activeKecamatanId: _activeKecamatan?.id,
                              selectedKecamatanId: widget.selectedKecamatan?.id,
                              isDrilled: _drillLevel != MapDrillLevel.kota,
                            ),
                          ),
                        ),

                        // 3. Label & Badge Kecamatan (Level Kota)
                        if (_drillLevel == MapDrillLevel.kota)
                          ..._districtPolygons.keys.map((kecId) {
                            final kec = kecById[kecId];
                            if (kec == null) return const SizedBox.shrink();

                            final isSelected =
                                widget.selectedKecamatan?.id == kec.id;
                            final riskColor = _getRiskColor(kec.riskLevel);
                            final centroid = _centroidCache[kecId]!;

                            return Positioned(
                              left: centroid.dx - 58,
                              top: centroid.dy - 24,
                              child: GestureDetector(
                                onTap: () =>
                                    _drillDownToKecamatan(kec, viewportSize),
                                behavior: HitTestBehavior.opaque,
                                child: Tooltip(
                                  message:
                                      'Klik untuk meninjau kelurahan/desa di Kec. ${kec.nama}',
                                  child: Container(
                                    width: 116,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFF0F172A)
                                              .withAlpha(245)
                                          : const Color(0xFF0B1120)
                                              .withAlpha(195),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected
                                            ? Colors.white
                                            : riskColor.withAlpha(180),
                                        width: isSelected ? 1.5 : 0.9,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          kec.nama
                                              .replaceAll(
                                                'Tanjung Karang ',
                                                'TK ',
                                              )
                                              .replaceAll(
                                                'Teluk Betung ',
                                                'TB ',
                                              ),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                            letterSpacing: 0.1,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: riskColor,
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            '${kec.jumlahKasus} kasus',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),

                        // 4. Node Kelurahan/Desa (Saat Drill-Down ke Kecamatan)
                        if (_drillLevel != MapDrillLevel.kota &&
                            _activeKecamatan != null)
                          ..._renderKelurahanClusters(activeKelurahanList),

                        // 5. Marker Faskes (RSUD / Puskesmas)
                        if (_showFaskesMarkers)
                          ...widget.faskesList.map((faskes) {
                            final point = _geoToCanvas(faskes.lat, faskes.lng);
                            final isRS = faskes.tipe.contains('Rumah Sakit');

                            return Positioned(
                              left: point.dx - 13,
                              top: point.dy - 13,
                              child: Tooltip(
                                message:
                                    '${faskes.nama}\n${faskes.alamat}${faskes.hasTCM ? "\nTCM GeneXpert Aktif" : ""}',
                                child: InkWell(
                                  onTap: () => widget.onSelectFaskes(faskes),
                                  child: Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: isRS
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF0284C7),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.8,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withAlpha(120),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      isRS
                                          ? Icons.local_hospital
                                          : Icons.medical_services,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),

                // Breadcrumb Navigasi Bertingkat (Kota -> Kecamatan -> Kelurahan/Desa)
                Positioned(
                  top: 12,
                  left: 12,
                  right: widget.selectedKecamatan != null
                      ? (isSmallScreen ? 12 : 332)
                      : 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withAlpha(242),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF1E293B)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(110),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => _drillUpToKota(viewportSize),
                          borderRadius: BorderRadius.circular(6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.layers_outlined,
                                color: Color(0xFF38BDF8),
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isSmallScreen
                                    ? 'Kota BDL'
                                    : 'Kota Bandar Lampung',
                                style: TextStyle(
                                  color: _drillLevel == MapDrillLevel.kota
                                      ? Colors.white
                                      : const Color(0xFF38BDF8),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_activeKecamatan != null) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.chevron_right,
                              color: Color(0xFF64748B),
                              size: 15,
                            ),
                          ),
                          Flexible(
                            child: InkWell(
                              onTap: _drillUpToKecamatan,
                              child: Text(
                                'Kec. ${_activeKecamatan!.nama}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color:
                                      _drillLevel == MapDrillLevel.kecamatan
                                          ? Colors.white
                                          : const Color(0xFF38BDF8),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (_activeKelurahan != null) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.chevron_right,
                              color: Color(0xFF64748B),
                              size: 15,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              'Kel. ${_activeKelurahan!.nama}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFFBBF24),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (_drillLevel != MapDrillLevel.kota)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF38BDF8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => _drillUpToKota(viewportSize),
                            icon: const Icon(Icons.arrow_upward, size: 13),
                            label: const Text(
                              'Kota',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Kontrol Peta (Toggle Faskes, Zoom In/Out, Reset)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Column(
                    children: [
                      _MapControlButton(
                        icon: _showFaskesMarkers
                            ? Icons.local_hospital
                            : Icons.local_hospital_outlined,
                        tooltip: _showFaskesMarkers
                            ? 'Sembunyikan Marker Faskes'
                            : 'Tampilkan Marker Faskes',
                        isActive: _showFaskesMarkers,
                        onTap: () => setState(
                          () => _showFaskesMarkers = !_showFaskesMarkers,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _MapControlButton(
                        icon: Icons.add,
                        tooltip: 'Perbesar Peta',
                        onTap: _zoomIn,
                      ),
                      const SizedBox(height: 6),
                      _MapControlButton(
                        icon: Icons.remove,
                        tooltip: 'Perkecil Peta',
                        onTap: _zoomOut,
                      ),
                      const SizedBox(height: 6),
                      _MapControlButton(
                        icon: Icons.center_focus_strong_outlined,
                        tooltip: 'Pusatkan Peta',
                        onTap: () => _centerAndFitMap(viewportSize),
                      ),
                    ],
                  ),
                ),

                // Legenda Kerawanan Collapsible
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withAlpha(240),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF1E293B)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => setState(
                            () => _isLegendExpanded = !_isLegendExpanded,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.info_outline,
                                color: Color(0xFF38BDF8),
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _drillLevel == MapDrillLevel.kota
                                    ? 'Zonasi Kecamatan'
                                    : 'Zonasi Kelurahan/Desa',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _isLegendExpanded
                                    ? Icons.keyboard_arrow_down
                                    : Icons.keyboard_arrow_up,
                                color: Colors.white60,
                                size: 15,
                              ),
                            ],
                          ),
                        ),
                        if (_isLegendExpanded || !isSmallScreen) ...[
                          const SizedBox(height: 6),
                          _LegendRow(
                            color: const Color(0xFFDC2626),
                            label: _drillLevel == MapDrillLevel.kota
                                ? 'Tinggi (≥ 35 kasus)'
                                : 'Tinggi (≥ 8 kasus)',
                          ),
                          const SizedBox(height: 4),
                          _LegendRow(
                            color: const Color(0xFFF59E0B),
                            label: _drillLevel == MapDrillLevel.kota
                                ? 'Sedang (18–34 kasus)'
                                : 'Sedang (4–7 kasus)',
                          ),
                          const SizedBox(height: 4),
                          _LegendRow(
                            color: const Color(0xFF10B981),
                            label: _drillLevel == MapDrillLevel.kota
                                ? 'Rendah (< 18 kasus)'
                                : 'Rendah (< 4 kasus)',
                          ),
                          const SizedBox(height: 4),
                          const _LegendRow(
                            color: Color(0xFFEF4444),
                            label: 'RSUD / Faskes Rujukan',
                            isCircle: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Panel Inspector Wilayah & Daftar Pasien per Kelurahan/Desa
                if (widget.selectedKecamatan != null)
                  Positioned(
                    top: isSmallScreen ? 56 : 12,
                    right: 12,
                    bottom: isSmallScreen ? null : 60,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: _RegionInspectorPanel(
                        kecamatan: widget.selectedKecamatan!,
                        kelurahanList: activeKelurahanList,
                        activeKelurahan: _activeKelurahan,
                        patientList: widget.patientList,
                        caseRecords: widget.caseRecords,
                        faskesById: faskesById,
                        isSmall: isSmallScreen,
                        isPublicGuest: widget.isPublicGuest,
                        onDrillToKelurahan: _drillDownToKelurahan,
                        onBackToKecamatan: _drillUpToKecamatan,
                        onClose: () => _drillUpToKota(viewportSize),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _renderKelurahanClusters(List<KelurahanData> kelurahanList) {
    if (_activeKecamatan == null) return const [];
    final centroid = _centroidCache[_activeKecamatan!.id];
    if (centroid == null) return const [];

    final count = kelurahanList.length;
    final List<Widget> widgets = [];

    for (int i = 0; i < count; i++) {
      final kel = kelurahanList[i];
      // Susun 2 cincin jika > 6 kelurahan agar label tidak tumpang tindih
      final bool outerRing = count > 6 && i.isOdd;
      final angle = (i * 2 * math.pi) / count;
      final distance = outerRing ? 82.0 : 48.0;

      final posX = centroid.dx + (distance * math.cos(angle));
      final posY = centroid.dy + (distance * math.sin(angle));

      final isSelected = _activeKelurahan?.id == kel.id;
      final riskColor = _getRiskColor(kel.riskLevel);

      widgets.add(
        Positioned(
          left: posX - 50,
          top: posY - 22,
          child: GestureDetector(
            onTap: () => _drillDownToKelurahan(kel),
            child: Tooltip(
              message: 'Klik untuk lihat daftar pasien di Kel. ${kel.nama}',
              child: Container(
                width: 100,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF0F172A).withAlpha(248)
                      : const Color(0xFF0B1120).withAlpha(215),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? const Color(0xFFFBBF24) : riskColor,
                    width: isSelected ? 1.8 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isSelected ? const Color(0xFFFBBF24) : riskColor)
                          .withAlpha(isSelected ? 120 : 50),
                      blurRadius: isSelected ? 10 : 4,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      kel.nama,
                      style: TextStyle(
                        color:
                            isSelected ? const Color(0xFFFBBF24) : Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: riskColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${kel.jumlahKasus} kasus',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  Offset _geoToCanvas(double lat, double lng) {
    const double minLat = -5.4850;
    const double maxLat = -5.3450;
    const double minLng = 105.1800;
    const double maxLng = 105.3450;

    final normX = (lng - minLng) / (maxLng - minLng);
    final normY = (maxLat - lat) / (maxLat - minLat);

    const double paddingX = 70.0;
    const double paddingY = 80.0;
    final usableW = mapCanvasWidth - (paddingX * 2);
    final usableH = mapCanvasHeight - (paddingY * 2);

    return Offset(paddingX + (normX * usableW), paddingY + (normY * usableH));
  }

  static Color _getRiskColor(RiskLevel level) {
    switch (level) {
      case RiskLevel.high:
        return const Color(0xFFDC2626);
      case RiskLevel.medium:
        return const Color(0xFFF59E0B);
      case RiskLevel.low:
        return const Color(0xFF10B981);
    }
  }

  static final Map<String, List<Offset>> _districtPolygons = {
    'kec_rbs': [const Offset(270, 75), const Offset(390, 65), const Offset(425, 140), const Offset(370, 175), const Offset(305, 190), const Offset(260, 140)],
    'kec_tjs': [const Offset(390, 65), const Offset(600, 70), const Offset(635, 160), const Offset(545, 195), const Offset(425, 140)],
    'kec_lbr': [const Offset(370, 175), const Offset(425, 140), const Offset(480, 190), const Offset(460, 255), const Offset(370, 245), const Offset(305, 190)],
    'kec_kdt': [const Offset(370, 245), const Offset(460, 255), const Offset(480, 325), const Offset(400, 350), const Offset(350, 300)],
    'kec_whl': [const Offset(480, 190), const Offset(545, 195), const Offset(615, 240), const Offset(590, 325), const Offset(480, 325), const Offset(460, 255)],
    'kec_skr': [const Offset(600, 70), const Offset(755, 100), const Offset(780, 250), const Offset(680, 315), const Offset(615, 240), const Offset(545, 195), const Offset(635, 160)],
    'kec_skb': [const Offset(680, 315), const Offset(780, 250), const Offset(845, 390), const Offset(810, 490), const Offset(710, 465), const Offset(645, 385)],
    'kec_kml': [const Offset(90, 225), const Offset(235, 215), const Offset(245, 350), const Offset(180, 440), const Offset(90, 390)],
    'kec_lkp': [const Offset(235, 215), const Offset(305, 190), const Offset(370, 245), const Offset(350, 300), const Offset(300, 325), const Offset(245, 350)],
    'kec_tkb': [const Offset(245, 350), const Offset(300, 325), const Offset(350, 300), const Offset(400, 350), const Offset(370, 420), const Offset(290, 430), const Offset(180, 440)],
    'kec_tkp': [const Offset(400, 350), const Offset(480, 325), const Offset(490, 400), const Offset(440, 430), const Offset(370, 420)],
    'kec_tkt': [const Offset(480, 325), const Offset(590, 325), const Offset(580, 415), const Offset(490, 400)],
    'kec_kdm': [const Offset(590, 325), const Offset(645, 385), const Offset(710, 465), const Offset(635, 490), const Offset(580, 415)],
    'kec_eng': [const Offset(440, 430), const Offset(490, 400), const Offset(510, 470), const Offset(450, 495)],
    'kec_tbu': [const Offset(390, 465), const Offset(450, 495), const Offset(470, 560), const Offset(400, 545)],
    'kec_tbb': [const Offset(180, 440), const Offset(290, 430), const Offset(390, 465), const Offset(400, 545), const Offset(370, 650), const Offset(225, 640), const Offset(155, 540)],
    'kec_tbs': [const Offset(400, 545), const Offset(470, 560), const Offset(485, 640), const Offset(430, 670), const Offset(370, 650)],
    'kec_tbt': [const Offset(370, 650), const Offset(430, 670), const Offset(460, 765), const Offset(360, 790), const Offset(290, 715)],
    'kec_bmw': [const Offset(470, 560), const Offset(510, 470), const Offset(580, 500), const Offset(560, 640), const Offset(485, 640)],
    'kec_pnj': [const Offset(580, 500), const Offset(635, 490), const Offset(710, 465), const Offset(810, 490), const Offset(845, 600), const Offset(790, 730), const Offset(645, 745), const Offset(560, 640)],
  };
}

/// Menggambar seluruh 20 poligon kecamatan dalam 1 CustomPainter agar ringan
class _AllDistrictsPainter extends CustomPainter {
  final Map<String, List<Offset>> polygons;
  final Map<String, KecamatanData> kecById;
  final String? activeKecamatanId;
  final String? selectedKecamatanId;
  final bool isDrilled;

  _AllDistrictsPainter({
    required this.polygons,
    required this.kecById,
    required this.activeKecamatanId,
    required this.selectedKecamatanId,
    required this.isDrilled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final entry in polygons.entries) {
      final kecId = entry.key;
      final points = entry.value;
      if (points.isEmpty) continue;

      final kec = kecById[kecId];
      if (kec == null) continue;

      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      path.close();

      final isCurrentKec = activeKecamatanId == kecId;
      final riskColor = _InteractiveGisMapState._getRiskColor(kec.riskLevel);
      final fillAlpha = isDrilled
          ? (isCurrentKec ? 185 : 30)
          : (selectedKecamatanId == kecId ? 180 : 90);

      fillPaint.color = riskColor.withAlpha(fillAlpha);
      canvas.drawPath(path, fillPaint);

      strokePaint
        ..color = isCurrentKec
            ? Colors.white
            : (isDrilled
                ? Colors.blueGrey.withAlpha(55)
                : riskColor.withAlpha(205))
        ..strokeWidth = isCurrentKec ? 2.8 : 1.1;
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AllDistrictsPainter oldDelegate) {
    return oldDelegate.activeKecamatanId != activeKecamatanId ||
        oldDelegate.selectedKecamatanId != selectedKecamatanId ||
        oldDelegate.isDrilled != isDrilled ||
        oldDelegate.kecById != kecById;
  }
}

class _BandarLampungBasemapPainter extends CustomPainter {
  const _BandarLampungBasemapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF1E293B).withAlpha(75)
      ..strokeWidth = 0.7;
    const step = 50.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final seaPaint = Paint()
      ..color = const Color(0xFF0369A1).withAlpha(55)
      ..style = PaintingStyle.fill;
    final seaPath = Path()
      ..moveTo(290, 715)
      ..lineTo(360, 790)
      ..lineTo(460, 765)
      ..lineTo(430, 670)
      ..lineTo(485, 640)
      ..lineTo(560, 640)
      ..lineTo(645, 745)
      ..lineTo(790, 730)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, 690)
      ..close();
    canvas.drawPath(seaPath, seaPaint);

    final seaCoastlinePaint = Paint()
      ..color = const Color(0xFF38BDF8).withAlpha(130)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawPath(seaPath, seaCoastlinePaint);

    final textPainter = TextPainter(
      text: const TextSpan(
        text: 'PERAIRAN TELUK LAMPUNG (SELAT SUNDA)',
        style: TextStyle(
          color: Color(0xFF38BDF8),
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 2.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, const Offset(375, 830));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LegendRow extends StatelessWidget {
  final Color color;
  final String label;
  final bool isCircle;

  const _LegendRow({
    required this.color,
    required this.label,
    this.isCircle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isCircle ? 9 : 12,
          height: isCircle ? 9 : 8,
          decoration: BoxDecoration(
            color: color,
            shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: isCircle ? null : BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 10),
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isActive;

  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isActive ? const Color(0xFF0284C7) : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        elevation: 4,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isActive
                    ? const Color(0xFF38BDF8)
                    : const Color(0xFF334155),
              ),
            ),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
        ),
      ),
    );
  }
}

class _RegionInspectorPanel extends StatelessWidget {
  final KecamatanData kecamatan;
  final List<KelurahanData> kelurahanList;
  final KelurahanData? activeKelurahan;
  final List<PatientProfile> patientList;
  final List<CaseRecord> caseRecords;
  final Map<String, FaskesData> faskesById;
  final bool isSmall;
  final bool isPublicGuest;
  final Function(KelurahanData) onDrillToKelurahan;
  final VoidCallback onBackToKecamatan;
  final VoidCallback onClose;

  const _RegionInspectorPanel({
    required this.kecamatan,
    required this.kelurahanList,
    required this.activeKelurahan,
    required this.patientList,
    required this.caseRecords,
    required this.faskesById,
    required this.isSmall,
    required this.isPublicGuest,
    required this.onDrillToKelurahan,
    required this.onBackToKecamatan,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final isKelLevel = activeKelurahan != null;
    final riskLevel =
        isKelLevel ? activeKelurahan!.riskLevel : kecamatan.riskLevel;
    final riskColor = _InteractiveGisMapState._getRiskColor(riskLevel);

    // Filter pasien dan kasus di kelurahan terpilih
    final kelPatients = isKelLevel
        ? patientList
            .where(
              (p) =>
                  p.kecamatanId == kecamatan.id &&
                  (p.kelurahanId == activeKelurahan!.id ||
                      p.kelurahanNama.toLowerCase() ==
                          activeKelurahan!.nama.toLowerCase()),
            )
            .toList()
        : const <PatientProfile>[];

    final linkedPatientIds = {for (final p in kelPatients) p.id};
    final extraCases = isKelLevel
        ? caseRecords
            .where(
              (c) =>
                  c.kecamatanId == kecamatan.id &&
                  c.kelurahan.toLowerCase() ==
                      activeKelurahan!.nama.toLowerCase() &&
                  (c.patientId == null ||
                      !linkedPatientIds.contains(c.patientId)),
            )
            .toList()
        : const <CaseRecord>[];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isSmall ? 265 : 310,
        maxHeight: isSmall ? 340 : 540,
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A).withAlpha(245),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF334155)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(140),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  if (isKelLevel)
                    IconButton(
                      tooltip: 'Kembali ke Kec. ${kecamatan.nama}',
                      icon: const Icon(
                        Icons.arrow_back,
                        color: Color(0xFF38BDF8),
                        size: 16,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: onBackToKecamatan,
                    ),
                  if (isKelLevel) const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isKelLevel
                              ? 'Kel. ${activeKelurahan!.nama}'
                              : 'Kec. ${kecamatan.nama}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          isKelLevel
                              ? 'Kec. ${kecamatan.nama} • Tingkat Desa/Kelurahan'
                              : '${kelurahanList.length} Kelurahan / Desa',
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white60,
                      size: 16,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: onClose,
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Metric grid
              Row(
                children: [
                  Expanded(
                    child: _metricTile(
                      'Total Kasus',
                      '${isKelLevel ? activeKelurahan!.jumlahKasus : kecamatan.jumlahKasus}',
                      riskColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricTile(
                      'Penduduk',
                      '${isKelLevel ? activeKelurahan!.jumlahPenduduk : kecamatan.jumlahPenduduk}',
                      const Color(0xFF38BDF8),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricTile(
                      'Zonasi',
                      riskLevel == RiskLevel.high
                          ? 'Merah'
                          : (riskLevel == RiskLevel.medium
                              ? 'Oranye'
                              : 'Hijau'),
                      riskColor,
                    ),
                  ),
                ],
              ),

              const Divider(color: Color(0xFF1E293B), height: 18),

              // Konten berdasarkan level
              if (!isKelLevel) ...[
                const Text(
                  'Pilih Kelurahan / Desa untuk cek pasien:',
                  style: TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ...kelurahanList.map((kel) {
                  final kColor =
                      _InteractiveGisMapState._getRiskColor(kel.riskLevel);
                  return InkWell(
                    onTap: () => onDrillToKelurahan(kel),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B).withAlpha(170),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF334155)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: kColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Kel. ${kel.nama}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${kel.jumlahKasus} kasus',
                            style: TextStyle(
                              color: kColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right,
                            color: Color(0xFF64748B),
                            size: 14,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ] else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pasien Terdata (${kelPatients.length + extraCases.length})',
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (isPublicGuest)
                      const Text(
                        'De-identifikasi',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 9.5,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (kelPatients.isEmpty && extraCases.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withAlpha(120),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Belum ada data individu pasien yang ditautkan ke kelurahan ini pada sesi ini (hanya data agregat wilayah).',
                      style: TextStyle(color: Colors.white60, fontSize: 10.5),
                    ),
                  )
                else ...[
                  ...kelPatients.map(
                    (p) => _buildPatientTile(context, p),
                  ),
                  ...extraCases.map(
                    (c) => _buildCaseTile(c),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricTile(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withAlpha(160),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 9),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildPatientTile(BuildContext context, PatientProfile p) {
    final sColor = _statusColor(p.status);
    final faskesName = faskesById[p.facilityId]?.nama ?? p.facilityId;

    return InkWell(
      onTap: isPublicGuest ? null : () => _showPatientQuickModal(context, p, faskesName),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B).withAlpha(180),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF334155)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: sColor.withAlpha(35),
              child: Text(
                p.jenisKelamin,
                style: TextStyle(
                  color: sColor,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isPublicGuest ? p.kodePasien : p.namaLengkap,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${p.kodePasien} • ${p.usia} th • ${p.status.label}',
                    style: TextStyle(color: sColor, fontSize: 9.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (!isPublicGuest)
              const Icon(
                Icons.open_in_new,
                color: Color(0xFF38BDF8),
                size: 14,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaseTile(CaseRecord c) {
    final sColor = _statusColor(c.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withAlpha(140),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: sColor.withAlpha(30),
            child: Text(
              c.jenisKelamin,
              style: TextStyle(
                color: sColor,
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.kodeKasus,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${c.usia} th • ${c.status.label}',
                  style: TextStyle(color: sColor, fontSize: 9.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showPatientQuickModal(
    BuildContext context,
    PatientProfile p,
    String faskesName,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            const Icon(Icons.person_pin, color: Color(0xFF38BDF8)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                p.namaLengkap,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailLine('Kode TB', p.kodePasien),
            _detailLine('NIK', p.nikMasked),
            if (p.noRm != null) _detailLine('No. RM SIMRS', p.noRm!),
            _detailLine('Usia / Gender', '${p.usia} th / ${p.jenisKelamin}'),
            _detailLine('Domisili', 'Kel. ${p.kelurahanNama}, Kec. ${kecamatan.nama}'),
            _detailLine('Faskes', faskesName),
            _detailLine('Status Terapi', p.status.label),
            _detailLine('Hasil Awal', p.hasilBtaAwal),
            _detailLine('PMO', '${p.pmoNama} (${p.pmoKontak})'),
            _detailLine(
              'Jadwal Obat Aktif',
              '${p.medicationSchedules.length} item obat',
            ),
          ],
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

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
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

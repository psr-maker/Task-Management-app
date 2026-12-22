import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';
import 'package:staff_work_track/core/widgets/web_ui.dart';
import 'package:staff_work_track/screen/super%20admin/Navigation/Reports/report_export.dart';
import 'package:staff_work_track/services/service_complaint_service.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class WarrantyComplaintsPage extends StatefulWidget {
  const WarrantyComplaintsPage({super.key});

  @override
  State<WarrantyComplaintsPage> createState() => _WarrantyComplaintsPageState();
}

class _WarrantyComplaintsPageState extends State<WarrantyComplaintsPage> {
  static const _black = Color(0xFF111827);
  static const _label = Color(0xFF374151);
  static const _fieldText = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: _black,
  );
  static const _itemText = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: _black,
  );

  final _newItemController = TextEditingController();
  final _itemSearchController = TextEditingController();
  final _itemSearchFocus = FocusNode();
  final _complaintController = TextEditingController();
  final _salesController = TextEditingController();

  List<String> _items = [];
  String? _selectedItem;
  bool _showItemResults = false;
  int _entryMonth = DateTime.now().month;
  int _entryYear = DateTime.now().year;
  bool _saving = false;
  bool _addingItem = false;
  String? _message;
  bool _messageError = false;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _newItemController.dispose();
    _itemSearchController.dispose();
    _itemSearchFocus.dispose();
    _complaintController.dispose();
    _salesController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    try {
      final items = await ServiceComplaintService.getItems();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (_) {}
  }

  void _show(String message, {bool error = false}) {
    setState(() {
      _message = message;
      _messageError = error;
    });
  }

  Future<void> _addItem() async {
    final itemName = _newItemController.text.trim();
    if (itemName.isEmpty) {
      _show('Enter the item name.', error: true);
      return;
    }

    setState(() => _addingItem = true);
    try {
      final saved = await ServiceComplaintService.addItem(itemName);
      _newItemController.clear();
      await _loadItems();
      if (!mounted) return;
      setState(() {
        _selectedItem = saved;
        _itemSearchController.text = saved;
        _showItemResults = false;
      });
      _show('Added $saved.');
    } catch (e) {
      if (!mounted) return;
      _show(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _addingItem = false);
    }
  }

  Future<void> _save() async {
    final itemName = (_selectedItem ?? '').trim();
    final complaints = int.tryParse(_complaintController.text.trim());
    final sales = int.tryParse(_salesController.text.trim());
    if (itemName.isEmpty) {
      _show('Select an item.', error: true);
      return;
    }
    if (complaints == null || complaints < 0) {
      _show('Enter the warranty counts.', error: true);
      return;
    }
    if (sales == null || sales < 0) {
      _show('Enter the sales count for that month.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await ServiceComplaintService.save(
        itemName: itemName,
        year: _entryYear,
        month: _entryMonth,
        complaintCount: complaints,
        salesCount: sales,
      );
      _complaintController.clear();
      _salesController.clear();
      _selectedItem = itemName;
      _itemSearchController.text = itemName;
      _showItemResults = false;
      await _loadItems();
      if (!mounted) return;
      _show('Saved $itemName for ${_months[_entryMonth - 1]} $_entryYear.');
    } catch (e) {
      if (!mounted) return;
      _show(e.toString().replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<String> get _filteredItems {
    final query = _itemSearchController.text.trim().toLowerCase();
    if (query.isEmpty) return _items;
    return [
      for (final item in _items)
        if (item.toLowerCase().contains(query)) item,
    ];
  }

  void _selectItem(String item) {
    setState(() {
      _selectedItem = item;
      _itemSearchController.text = item;
      _showItemResults = false;
    });
    _itemSearchFocus.unfocus();
  }

  void _closeItemResults() {
    if (!_showItemResults) return;
    setState(() => _showItemResults = false);
    _itemSearchFocus.unfocus();
  }

  void _toggleItemResults() {
    setState(() => _showItemResults = !_showItemResults);
    if (_showItemResults) {
      _itemSearchFocus.requestFocus();
    } else {
      _itemSearchFocus.unfocus();
    }
  }

  Widget _itemSearchField() {
    final matches = _filteredItems;
    return TapRegion(
      onTapOutside: (_) => _closeItemResults(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _itemSearchController,
            focusNode: _itemSearchFocus,
            style: _itemText,
            cursorColor: _black,
            decoration: _decoration('Item select').copyWith(
              hintText: 'Search item',
              prefixIcon: const Icon(Icons.search, size: 18, color: _black),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_itemSearchController.text.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear',
                      onPressed: () {
                        setState(() {
                          _itemSearchController.clear();
                          _selectedItem = null;
                          _showItemResults = true;
                        });
                        _itemSearchFocus.requestFocus();
                      },
                      icon: const Icon(Icons.close, size: 18, color: _black),
                    ),
                  IconButton(
                    tooltip: _showItemResults ? 'Close item list' : 'Open item list',
                    onPressed: _toggleItemResults,
                    icon: Icon(
                      _showItemResults
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: _black,
                    ),
                  ),
                ],
              ),
            ),
            onTap: () {
              if (_showItemResults) {
                _closeItemResults();
              } else {
                setState(() => _showItemResults = true);
              }
            },
            onChanged: (value) {
              final typed = value.trim().toLowerCase();
              String? exact;
              for (final item in _items) {
                if (item.toLowerCase() == typed) {
                  exact = item;
                  break;
                }
              }
              setState(() {
                _showItemResults = true;
                _selectedItem = exact;
              });
            },
          ),
          if (_showItemResults) ...[
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 180),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD1D5DB)),
              ),
              child: matches.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'No matching item',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _label,
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final item = matches[index];
                        final selected = item == _selectedItem;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          title: Text(item, style: _itemText),
                          onTap: () => _selectItem(item),
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final web = !AppLayout.isMobile(context);
    final years = [for (var year = DateTime.now().year + 2; year >= 2024; year--) year];
    return Scaffold(
      backgroundColor: WebPushedChrome.background(context),
      appBar: web
          ? null
          : AppBar(
              title: const Text('Warranty Complaints'),
            ),
      body: WebPushedChrome.body(
        context,
        title: web ? 'Warranty Complaints' : null,
        subtitle: web ? 'Add an item, then enter the monthly complaint and sales counts.' : null,
        panel: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final innerWidth = (constraints.maxWidth - 32).clamp(160.0, constraints.maxWidth);
            final itemWidth = web ? 280.0 : innerWidth;
            return ListView(
          children: [
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _message!,
                  style: TextStyle(
                    fontSize: 13,
                    color: _messageError ? WebTheme.danger : WebTheme.brandOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            _panel(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Add item',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Type a new item name, then add it to the item list.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _label,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: itemWidth,
                        child: TextField(
                          controller: _newItemController,
                          style: _fieldText,
                          cursorColor: _black,
                          decoration: _decoration('Item name'),
                          onSubmitted: (_) => _addingItem ? null : _addItem(),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _addingItem ? null : _addItem,
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(
                          _addingItem ? 'Adding' : 'Add Item',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _panel(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Add details',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Search and select the item, choose the month and year, then enter the warranty counts and sales count.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _label,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _itemSearchField()),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _entryMonth,
                          isExpanded: true,
                          dropdownColor: Colors.white,
                          iconEnabledColor: _black,
                          style: _itemText,
                          decoration: _decoration('Month'),
                          items: [
                            for (var i = 0; i < 12; i++)
                              DropdownMenuItem(
                                value: i + 1,
                                child: Text(_months[i], style: _itemText),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _entryMonth = value);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: years.contains(_entryYear) ? _entryYear : years.first,
                          isExpanded: true,
                          dropdownColor: Colors.white,
                          iconEnabledColor: _black,
                          style: _itemText,
                          decoration: _decoration('Year'),
                          items: [
                            for (final year in years)
                              DropdownMenuItem(
                                value: year,
                                child: Text('$year', style: _itemText),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _entryYear = value);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _complaintController,
                          style: _fieldText,
                          cursorColor: _black,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: _decoration('Warranty counts'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _salesController,
                          style: _fieldText,
                          cursorColor: _black,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: _decoration('Sales count'),
                        ),
                      ),
                    ],
                  ),
                  if (_items.isEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Add an item first, then select it here.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _label,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving ? 'Saving' : 'Save',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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
    );
  }
}

class WarrantyReportsPage extends StatelessWidget {
  const WarrantyReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final web = !AppLayout.isMobile(context);
    return Scaffold(
      backgroundColor: WebPushedChrome.background(context),
      appBar: web
          ? null
          : AppBar(
              title: const Text('Warranty Reports'),
            ),
      body: WebPushedChrome.body(
        context,
        title: web ? 'Warranty Reports' : null,
        panel: false,
        child: const WarrantyReportsPanel(),
      ),
    );
  }
}

class WarrantyReportsPanel extends StatefulWidget {
  const WarrantyReportsPanel({super.key});

  @override
  State<WarrantyReportsPanel> createState() => _WarrantyReportsPanelState();
}

class _WarrantyReportsPanelState extends State<WarrantyReportsPanel> {
  int _reportYear = DateTime.now().year;
  bool _loadingReport = true;
  bool _downloading = false;
  String? _reportError;
  Map<String, dynamic> _report = {};

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _loadingReport = true;
      _reportError = null;
    });
    try {
      var report = await ServiceComplaintService.getReport(_reportYear);
      if (!_reportMapHasData(report)) {
        for (final year in [_reportYear - 1, _reportYear + 1, DateTime.now().year]) {
          if (year == _reportYear || year < 2020) continue;
          final fallback = await ServiceComplaintService.getReport(year);
          if (_reportMapHasData(fallback)) {
            report = fallback;
            break;
          }
        }
      }
      if (!mounted) return;
      final reportYear = report['year'] ?? report['Year'];
      setState(() {
        _report = report;
        _reportError = null;
        if (reportYear is num && reportYear.toInt() >= 2020) {
          _reportYear = reportYear.toInt();
        }
        _loadingReport = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _report = {};
        _reportError = e.toString().replaceFirst('Exception: ', '');
        _loadingReport = false;
      });
    }
  }

  bool _reportMapHasData(Map<String, dynamic> report) {
    final items = report['items'] ?? report['Items'];
    if (items is! List) return false;
    for (final raw in items) {
      if (raw is Map && _itemHasData(Map<String, dynamic>.from(raw))) return true;
    }
    return false;
  }

  List<dynamic> get _reportItems {
    final items = _report['items'] ?? _report['Items'];
    return items is List ? items : const [];
  }

  Map<String, dynamic> get _reportTotals {
    final totals = _report['totals'] ?? _report['Totals'];
    if (totals is Map) return Map<String, dynamic>.from(totals);
    return <String, dynamic>{};
  }

  bool get _hasReportData {
    for (final raw in _reportItems) {
      if (raw is Map && _itemHasData(Map<String, dynamic>.from(raw))) return true;
    }
    return false;
  }

  bool _itemHasData(Map<String, dynamic> item) {
    if (_rowComplaints(item) > 0 || _rowSales(item) > 0) return true;
    final months = (item['months'] ?? item['Months']) is List
        ? (item['months'] ?? item['Months']) as List
        : const [];
    for (final raw in months) {
      if (raw is! Map) continue;
      final complaints = _asInt(raw['complaints'] ?? raw['Complaints']);
      final sales = _asInt(raw['sales'] ?? raw['Sales']);
      if (complaints > 0 || sales > 0) return true;
    }
    return false;
  }

  int _rowComplaints(Map<String, dynamic> row) {
    final total = _asInt(row['totalComplaints'] ?? row['TotalComplaints']);
    if (total > 0) return total;
    final months = (row['months'] ?? row['Months']) is List
        ? (row['months'] ?? row['Months']) as List
        : const [];
    var sum = 0;
    for (final raw in months) {
      if (raw is Map) sum += _asInt(raw['complaints'] ?? raw['Complaints']);
    }
    return sum;
  }

  int _rowSales(Map<String, dynamic> row) {
    final total = _asInt(row['totalSales'] ?? row['TotalSales']);
    if (total > 0) return total;
    final months = (row['months'] ?? row['Months']) is List
        ? (row['months'] ?? row['Months']) as List
        : const [];
    var sum = 0;
    for (final raw in months) {
      if (raw is Map) sum += _asInt(raw['sales'] ?? raw['Sales']);
    }
    return sum;
  }

  Future<void> _downloadExcel() async {
    if (_downloading || !_hasReportData) {
      if (!_hasReportData && mounted) {
        showAppMessage(context, 'No warranty complaints report');
      }
      return;
    }
    setState(() => _downloading = true);
    try {
      final headers = <String>[
        'Item',
        for (final slot in _periodSlots) slot.label,
        'Total',
        'Complaints per month',
        'Complaints % per month',
        'Total sale',
        'Sales per month',
      ];
      final rows = <List<String>>[
        for (final raw in _reportItems)
          if (raw is Map && _itemHasData(Map<String, dynamic>.from(raw)))
            _excelItemRow(Map<String, dynamic>.from(raw)),
        _excelTotalRow(_reportTotals),
      ];
      final path = await ReportExport.saveWorkbook(
        fileTitle: 'Warranty complaints report $_reportYear',
        sheets: [
          ReportSheet(
            name: 'Warranty reports',
            title: 'Warranty complaints report',
            subtitle: _periodTitle,
            headers: headers,
            rows: rows,
            totalRows: {rows.length - 1},
          ),
        ],
      );
      if (!mounted || path.isEmpty) return;
      showAppMessage(context, 'Excel downloaded', isError: false);
    } catch (_) {
      if (!mounted) return;
      showAppMessage(context, 'Could not download Excel');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  List<String> _excelItemRow(Map<String, dynamic> item) {
    return _reportCells(item, grandTotal: false);
  }

  List<String> _excelTotalRow(Map<String, dynamic> totals) {
    return _reportCells(totals, grandTotal: true);
  }

  List<String> _reportCells(Map<String, dynamic> row, {required bool grandTotal}) {
    final months = (row['months'] ?? row['Months']) is List
        ? (row['months'] ?? row['Months']) as List
        : const [];
    final complaints = _rowComplaints(row);
    final sales = _rowSales(row);
    return [
      grandTotal ? 'Grand total' : (row['itemName'] ?? row['ItemName'] ?? '').toString(),
      for (final slot in _periodSlots) '${_monthComplaints(months, slot)}',
      '$complaints',
      _decimal(row['complaintsPerMonth'] ?? row['ComplaintsPerMonth'] ?? complaints / 12),
      _percent(row['totalPercent'] ?? row['TotalPercent']),
      '$sales',
      _decimal(row['salesPerMonth'] ?? row['SalesPerMonth'] ?? sales / 12),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final years = [for (var year = DateTime.now().year + 2; year >= 2024; year--) year];
    return ListView(
      children: [
        Row(
          children: [
            SizedBox(
              width: 170,
              child: DropdownButtonFormField<int>(
                value: years.contains(_reportYear) ? _reportYear : years.first,
                isExpanded: true,
                dropdownColor: Colors.white,
                iconEnabledColor: const Color(0xFF111827),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF111827),
                ),
                decoration: _decoration('Year'),
                items: [
                  for (final year in years)
                    DropdownMenuItem(
                      value: year,
                      child: Text(
                        '$year',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF111827),
                        ),
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _reportYear = value);
                  _loadReport();
                },
              ),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: _loadingReport || _downloading ? null : _downloadExcel,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(
                _downloading ? 'Downloading' : 'Download Excel',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _panel(
          context,
          child: _loadingReport
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: RotatingFlower()),
                )
              : _reportTable(context),
        ),
      ],
    );
  }

  Widget _reportTable(BuildContext context) {
    final items = _reportItems;
    final totals = _reportTotals;
    if (_reportError != null && _reportError!.trim().isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          _reportError!,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF111827),
          ),
        ),
      );
    }
    if (!_hasReportData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'No warranty complaints report',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF111827),
          ),
        ),
      );
    }

    final headers = <String>[
      'Item',
      for (final slot in _periodSlots) slot.label,
      'Total',
      'Per month',
      '% per month',
      'Total sale',
      'Sale / month',
    ];
    final itemRows = <List<String>>[
      for (final raw in items)
        if (raw is Map && _itemHasData(Map<String, dynamic>.from(raw)))
          _reportCells(Map<String, dynamic>.from(raw), grandTotal: false),
    ];
    final totalValues = _reportCells(totals, grandTotal: true);
    final totalIndex = 1 + _periodSlots.length;
    final totalSaleIndex = totalIndex + 3;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SizedBox(
          width: constraints.maxWidth,
          child: Table(
            columnWidths: {
              0: const FlexColumnWidth(2.4),
              for (var index = 1; index < headers.length; index++)
                index: const FlexColumnWidth(1),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder.all(color: const Color(0xFFD1D5DB), width: 0.6),
            children: [
              TableRow(
                decoration: BoxDecoration(color: WebTheme.brandSoftOf(context)),
                children: [
                  for (final header in headers)
                    _tableCell(
                      header,
                      header: true,
                      color: const Color(0xFF111827),
                    ),
                ],
              ),
              for (final values in itemRows)
                TableRow(
                  children: [
                    for (var index = 0; index < values.length; index++)
                      _tableCell(
                        values[index],
                        alignLeft: index == 0,
                        color: index == totalIndex
                            ? const Color(0xFFDC2626)
                            : index == totalSaleIndex
                                ? const Color(0xFF15803D)
                                : const Color(0xFF111827),
                        bold: index == 0 || index == totalIndex || index == totalSaleIndex,
                      ),
                  ],
                ),
              TableRow(
                decoration: const BoxDecoration(color: Color(0xFFEFF6FF)),
                children: [
                  for (var index = 0; index < totalValues.length; index++)
                    _tableCell(
                      totalValues[index],
                      alignLeft: index == 0,
                      color: index == totalIndex
                          ? const Color(0xFFDC2626)
                          : index == totalSaleIndex
                              ? const Color(0xFF15803D)
                              : const Color(0xFF1D4ED8),
                      bold: true,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tableCell(
    String text, {
    required Color color,
    bool header = false,
    bool bold = false,
    bool alignLeft = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
      child: Text(
        text,
        textAlign: alignLeft || header && text == 'Item' ? TextAlign.left : TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: header ? 10 : 11,
          fontWeight: header || bold ? FontWeight.w700 : FontWeight.w500,
          color: color,
          height: 1.15,
        ),
      ),
    );
  }

  List<_ReportMonth> get _periodSlots {
    final months = _reportTotals['months'] ?? _reportTotals['Months'];
    if (months is List && months.isNotEmpty) {
      const short = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return [
        for (final raw in months)
          if (raw is Map)
            _ReportMonth(
              year: _asInt(raw['year'] ?? raw['Year']),
              month: _asInt(raw['month'] ?? raw['Month']),
              label: () {
                final given = (raw['label'] ?? raw['Label'] ?? '').toString().trim();
                if (given.isNotEmpty) return given;
                final month = _asInt(raw['month'] ?? raw['Month']);
                final year = _asInt(raw['year'] ?? raw['Year']);
                if (month < 1 || month > 12) return '';
                if (year <= 0) return short[month - 1];
                return '${short[month - 1]}-${(year % 100).toString().padLeft(2, '0')}';
              }(),
            ),
      ];
    }
    const short = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final slots = <_ReportMonth>[];
    void add(int year, int month) {
      slots.add(_ReportMonth(
        year: year,
        month: month,
        label: '${short[month - 1]}-${(year % 100).toString().padLeft(2, '0')}',
      ));
    }
    for (var month = 1; month <= 12; month++) {
      add(_reportYear, month);
    }
    return slots;
  }

  String get _periodTitle {
    final period = (_report['period'] ?? _report['Period'] ?? '').toString().trim();
    if (period.isNotEmpty) return period;
    final year = _asInt(_report['year'] ?? _report['Year']);
    if (year > 0) return 'Year $year';
    return 'Year $_reportYear';
  }

  int _monthComplaints(List months, _ReportMonth slot) {
    for (final raw in months) {
      if (raw is! Map) continue;
      final month = _asInt(raw['month'] ?? raw['Month']);
      final year = _asInt(raw['year'] ?? raw['Year']);
      if (month == slot.month && (year == 0 || year == slot.year)) {
        return _asInt(raw['complaints'] ?? raw['Complaints']);
      }
    }
    return 0;
  }

  int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  String _decimal(dynamic value) {
    final number = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return number.toStringAsFixed(2);
  }

  String _percent(dynamic value) {
    final number = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return number.toStringAsFixed(2);
  }
}

class _ReportMonth {
  final int year;
  final int month;
  final String label;

  const _ReportMonth({
    required this.year,
    required this.month,
    required this.label,
  });
}

Widget _panel(BuildContext context, {required Widget child}) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: WebTheme.lineOf(context)),
    ),
    child: child,
  );
}

InputDecoration _decoration(String label) {
  const labelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: Color(0xFF374151),
  );
  return InputDecoration(
    labelText: label,
    labelStyle: labelStyle,
    floatingLabelStyle: labelStyle,
    hintStyle: labelStyle,
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFF111827), width: 1.4),
    ),
  );
}

/// True when the item (goal or task) is past its due date and not completed.
///
/// [statusOverride] lets a task use the viewing user's own status instead of
/// the shared one.
bool isOverdueItem(Map item, {String? statusOverride}) {
  final status = (statusOverride ?? item['status'] ?? item['Status'] ?? '')
      .toString()
      .toLowerCase()
      .replaceAll(' ', '')
      .replaceAll('_', '');
  if (status == 'completed') return false;

  final raw = item['dueDate'] ??
      item['DueDate'] ??
      item['due_Date'] ??
      item['Due_Date'];
  if (raw == null) return false;
  final due = DateTime.tryParse(raw.toString());
  if (due == null || due.year <= 1) return false;

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return DateTime(due.year, due.month, due.day).isBefore(today);
}

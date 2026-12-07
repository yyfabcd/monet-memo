/// 轻量人性化时间格式化工具
class TimeFormat {
  TimeFormat._();

  static String relative(int epochMs) {
    final now = DateTime.now();
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final diff = now.difference(dt);

    if (diff.inSeconds < 45) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';

    final isToday =
        now.year == dt.year && now.month == dt.month && now.day == dt.day;
    final hhmm =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    if (isToday) return '今天 $hhmm';

    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday =
        yesterday.year == dt.year &&
        yesterday.month == dt.month &&
        yesterday.day == dt.day;
    if (isYesterday) return '昨天 $hhmm';

    if (now.year == dt.year) {
      return '${dt.month}月${dt.day}日 $hhmm';
    }
    return '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')}';
  }

  static String todayHeader() {
    final now = DateTime.now();
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final wk = weekdays[now.weekday - 1];
    return '${now.month}月${now.day}日 · $wk';
  }
}

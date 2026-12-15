enum Kind {
  study('Study'),
  work('Work');

  const Kind(this.label);
  final String label;
}

class Session {
  const Session(this.id, this.kind, this.title, this.start, this.end);
  final int id;
  final Kind kind;
  final String title;
  final DateTime start;
  final DateTime? end;

  factory Session.decode(Map data) => Session(
    data['id'] as int, Kind.values.byName(data['kind'] as String),
    data['title'] as String, DateTime.fromMillisecondsSinceEpoch(data['start'] as int),
    data['end'] == null ? null : DateTime.fromMillisecondsSinceEpoch(data['end'] as int),
  );

  String get name => title.isEmpty ? '${kind.label} session' : title;
  Duration elapsed(DateTime now) {
    final delta = (end ?? now).difference(start);
    return delta.isNegative ? Duration.zero : delta;
  }

  Duration onDay(DateTime day, DateTime now) {
    final first = midnight(day);
    final next = midnight(day, 1);
    final from = start.isAfter(first) ? start : first;
    final until = (end ?? now).isBefore(next) ? (end ?? now) : next;
    return until.isAfter(from) ? until.difference(from) : Duration.zero;
  }
}

DateTime midnight(DateTime d, [int offset = 0]) =>
    DateTime(d.year, d.month, d.day + offset);

class Day {
  Day(this.date, List<Session> sessions, DateTime now) {
    for (final s in sessions) {
      final part = s.onDay(date, now);
      if (s.kind == Kind.study) {
        study += part;
      } else {
        work += part;
      }
    }
  }
  final DateTime date;
  Duration study = Duration.zero;
  Duration work = Duration.zero;
  Duration get total => study + work;
}

String two(int value) => value.toString().padLeft(2, '0');
String clock(Duration d) => '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
String brief(Duration d) {
  if (d.inMinutes == 0) return '${d.inSeconds}s';
  if (d.inHours == 0) return '${d.inMinutes}m';
  return '${d.inHours}h ${two(d.inMinutes % 60)}m';
}
const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
String dateLabel(DateTime d) => '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';
String timeLabel(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

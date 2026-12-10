class StudyCard {
  final String question, answer, subject;
  int attempts = 0, correct = 0, streak = 0;
  DateTime due;
  StudyCard({required this.question, required this.answer, required this.subject, DateTime? now}) : due = now ?? DateTime.now();
  void review(bool known, {DateTime? now}) {
    attempts++;
    if (known) { correct++; streak++; } else { streak = 0; }
    final days = known ? [1,3,7,14,30][(streak-1).clamp(0,4).toInt()] : 0;
    due = (now ?? DateTime.now()).add(known ? Duration(days:days) : const Duration(minutes:10));
  }
  bool isDue(DateTime now) => !due.isAfter(now);
}
List<StudyCard> importCards(String source, String subject) {
  if(subject.trim().isEmpty || subject.trim().length > 500 || source.length > 12000) throw FormatException('Invalid input');
  final rows = <StudyCard>[];
  for(final line in source.split('\n')) {
    if(line.trim().isEmpty) continue;
    final i = line.indexOf('|');
    if(i < 1) throw FormatException('Expected question|answer');
    final q=line.substring(0,i).trim(), a=line.substring(i+1).trim();
    if(q.isEmpty || a.isEmpty || q.length>350 || a.length>500) throw FormatException('Invalid card');
    rows.add(StudyCard(question:q,answer:a,subject:subject.trim()));
  }
  if(rows.isEmpty || rows.length>50) throw FormatException('Expected 1–50 cards');
  return rows;
}
class ExamSession {
  final List<StudyCard> cards;
  int index=0, correct=0;
  ExamSession(List<StudyCard> source):cards=List.unmodifiable(source);
  bool get finished => index>=cards.length;
  void submit(String answer) {
    if(finished) throw StateError('Exam finished');
    if(answer.trim().toLowerCase()==cards[index].answer.trim().toLowerCase()) correct++;
    index++;
  }
  double get score => index==0?0:100*correct/index;
}

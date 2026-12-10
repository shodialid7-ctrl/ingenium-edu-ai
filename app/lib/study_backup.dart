import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'study_core.dart';
import 'study_statistics.dart';

class StudyBackup {
  static const maxBytes=10000000;
  static const maxCards=10000;
  final List<StudyCard> cards;
  final List<ExamRecord> exams;
  const StudyBackup(this.cards,this.exams);

  static Map<String,dynamic> cardJson(StudyCard c)=>{'q':c.question,'a':c.answer,'s':c.subject,'attempts':c.attempts,'correct':c.correct,'streak':c.streak,'due':c.due.toUtc().toIso8601String()};
  static StudyCard parseCard(Map<String,dynamic> j){
    final q=j['q'] as String,a=j['a'] as String,s=j['s'] as String;
    final attempts=j['attempts'] as int,correct=j['correct'] as int,streak=j['streak'] as int;
    if(q.trim().isEmpty||q.length>350||a.trim().isEmpty||a.length>500||s.trim().isEmpty||s.length>500||
       attempts<0||attempts>1000000||correct<0||correct>attempts||streak<0||streak>correct)throw const FormatException('Invalid card');
    return StudyCard(question:q,answer:a,subject:s)..attempts=attempts..correct=correct..streak=streak..due=DateTime.parse(j['due'] as String);
  }
  factory StudyBackup.decode(Uint8List bytes){
    if(bytes.isEmpty||bytes.length>maxBytes)throw const FormatException('Backup size');
    final j=jsonDecode(utf8.decode(bytes)) as Map<String,dynamic>;
    if(j['format']!='ingenium-study-backup'||j['version']!=1)throw const FormatException('Unsupported backup');
    final c=j['cards'] as List,e=j['exams'] as List;
    if(c.length>maxCards||e.length>500)throw const FormatException('Record limit');
    return StudyBackup(c.map((v)=>parseCard(Map<String,dynamic>.from(v as Map))).toList(),
      e.map((v)=>ExamRecord.fromJson(Map<String,dynamic>.from(v as Map))).toList());
  }
  Uint8List encode(){
    final bytes=Uint8List.fromList(utf8.encode(jsonEncode({'format':'ingenium-study-backup','version':1,'cards':cards.map(cardJson).toList(),'exams':exams.map((e)=>e.toJson()).toList()})));
    // Validate our own export with the same rules as an imported file.
    StudyBackup.decode(bytes);
    return bytes;
  }
  StudyBackup merge(StudyBackup incoming){
    String cardId(StudyCard c)=>jsonEncode([c.subject,c.question,c.answer]);
    String examId(ExamRecord e)=>jsonEncode([e.date.toUtc().toIso8601String(),e.correct,e.total,e.subject]);
    final c=[...cards],e=[...exams];
    final seenCards=c.map(cardId).toSet(),seenExams=e.map(examId).toSet();
    for(final item in incoming.cards){if(seenCards.add(cardId(item)))c.add(item);}
    for(final item in incoming.exams){if(seenExams.add(examId(item)))e.add(item);}
    e.sort((a,b)=>a.date.compareTo(b.date));
    // Reject over-limit merges rather than silently dropping existing history.
    if(c.length>maxCards||e.length>500)throw const FormatException('Merged backup exceeds limits');
    return StudyBackup(c,e);
  }
  Future<bool> exportFile() async {
    final bytes=encode();
    final result=await FilePicker.platform.saveFile(dialogTitle:'Export INGENIUM study backup',fileName:'ingenium-study-backup.json',type:FileType.custom,allowedExtensions:['json'],bytes:Platform.isAndroid?bytes:null);
    if(result==null)return false;
    if(Platform.isWindows){await File(result).writeAsBytes(bytes,flush:true);}
    return true;
  }
  static Future<StudyBackup?> pick() async {
    final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],allowMultiple:false,withData:false);
    if(result==null)return null;
    final picked=result.files.single;
    if(picked.path==null||picked.size>maxBytes)throw const FormatException('Backup size or path');
    final out=BytesBuilder(copy:false);
    await for(final chunk in File(picked.path!).openRead()){
      if(out.length+chunk.length>maxBytes)throw const FormatException('Backup size');
      out.add(chunk);
    }
    return StudyBackup.decode(out.takeBytes());
  }
  Future<void> store() async {
    final p=await SharedPreferences.getInstance();
    final oldCards=p.getString('cards'),oldExams=p.getString(ExamHistory.key);
    final newCards=jsonEncode(cards.map(cardJson).toList()),newExams=jsonEncode(exams.map((e)=>e.toJson()).toList());
    try{
      if(!await p.setString('cards',newCards))throw StateError('Cards save failed');
      if(!await p.setString(ExamHistory.key,newExams))throw StateError('Exams save failed');
    }catch(_){
      // Best effort rollback; these preferences are not a transactional database.
      if(oldCards==null){await p.remove('cards');}else{await p.setString('cards',oldCards);}
      if(oldExams==null){await p.remove(ExamHistory.key);}else{await p.setString(ExamHistory.key,oldExams);}
      rethrow;
    }
  }
}

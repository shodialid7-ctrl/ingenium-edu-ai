import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'study_core.dart';

class ExamRecord {
  final DateTime date;
  final int correct,total;
  final String subject;
  const ExamRecord(this.date,this.correct,this.total,this.subject);
  double get score=>100*correct/total;
  factory ExamRecord.completed(ExamSession session){
    if(!session.finished||session.cards.isEmpty)throw StateError('Exam not completed');
    final subjects=session.cards.map((c)=>c.subject).toSet();
    return ExamRecord(DateTime.now(),session.correct,session.cards.length,subjects.length==1?subjects.first:'Mixed');
  }
  Map<String,dynamic> toJson()=>{'date':date.toIso8601String(),'correct':correct,'total':total,'subject':subject};
  factory ExamRecord.fromJson(Map<String,dynamic> json){
    final r=ExamRecord(DateTime.parse(json['date'] as String),json['correct'] as int,json['total'] as int,json['subject'] as String);
    if(r.total<1||r.correct<0||r.correct>r.total||r.subject.trim().isEmpty)throw const FormatException('Invalid exam');
    return r;
  }
}

class ExamHistory {
  static const key='exam_history_v1';
  static Future<List<ExamRecord>> load() async{
    final p=await SharedPreferences.getInstance();
    final rows=jsonDecode(p.getString(key)??'[]') as List;
    return rows.map((v)=>ExamRecord.fromJson(Map<String,dynamic>.from(v as Map))).toList();
  }
  static Future<void> save(List<ExamRecord> records) async{
    final p=await SharedPreferences.getInstance();
    final recent=records.length>500?records.sublist(records.length-500):records;
    if(!await p.setString(key,jsonEncode(recent.map((r)=>r.toJson()).toList())))throw StateError('Save failed');
  }
}

class SubjectProgress {
  final String name;
  int cards=0,attempts=0,correct=0,due=0;
  SubjectProgress(this.name);
  double? get accuracy=>attempts==0?null:correct/attempts;
}

List<SubjectProgress> subjectProgress(List<StudyCard> cards,DateTime now){
  final groups=<String,SubjectProgress>{};
  for(final c in cards){
    final g=groups.putIfAbsent(c.subject,()=>SubjectProgress(c.subject));
    g.cards++;g.attempts+=c.attempts;g.correct+=c.correct;
    if(c.isDue(now))g.due++;
  }
  return groups.values.toList()..sort((a,b)=>(a.accuracy??2).compareTo(b.accuracy??2));
}

class StatisticsView extends StatelessWidget{
  final List<StudyCard> cards;
  final List<ExamRecord> exams;
  final String language;
  final bool historyReady;
  final Future<void> Function() onClear;
  const StatisticsView({super.key,required this.cards,required this.exams,required this.language,required this.historyReady,required this.onClear});
  String t(String en,String ru,String uz)=>language=='ru'?ru:language=='uz'?uz:en;
  @override Widget build(BuildContext context){
    final groups=subjectProgress(cards,DateTime.now());
    final reviews=cards.fold<int>(0,(s,c)=>s+c.attempts);
    final correct=cards.fold<int>(0,(s,c)=>s+c.correct);
    final totalExam=exams.fold<int>(0,(s,e)=>s+e.total);
    final rightExam=exams.fold<int>(0,(s,e)=>s+e.correct);
    final recent=exams.reversed.take(10).toList().reversed.toList();
    final weak=groups.where((g)=>g.attempts>=3&&(g.accuracy??1)<0.7).toList();
    return ListView(padding:const EdgeInsets.all(20),children:[
      Text(t('Study statistics','Статистика обучения','Ta’lim statistikasi'),style:Theme.of(context).textTheme.headlineSmall),
      Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('${t("Reviews","Повторения","Takrorlash")}: $reviews'),
        Text('${t("Review accuracy","Точность повторений","Takrorlash aniqligi")}: ${reviews==0?"—":"${(100*correct/reviews).round()}%"}'),
        Text('${t("Exams retained","Экзамены в истории","Saqlangan imtihonlar")}: ${historyReady?exams.length:"—"}'),
        Text('${t("Exam accuracy","Точность экзаменов","Imtihon aniqligi")}: ${totalExam==0?"—":"${(100*rightExam/totalExam).round()}%"}'),
      ]))),
      Text(t('Subjects','Предметы','Fanlar'),style:Theme.of(context).textTheme.titleLarge),
      if(groups.isEmpty)Text(t('No cards yet','Карточек пока нет','Kartochkalar yo‘q')),
      for(final g in groups)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(g.name,style:Theme.of(context).textTheme.titleMedium),
        Text('${t("Cards","Карточки","Kartochkalar")}: ${g.cards} · ${t("Due","К повторению","Takrorlash kerak")}: ${g.due}'),
        Text('${g.correct}/${g.attempts} · ${g.accuracy==null?"—":"${(100*g.accuracy!).round()}%"}'),
        if(g.accuracy!=null)LinearProgressIndicator(value:g.accuracy!.clamp(0.0,1.0).toDouble()),
      ]))),
      Text(t('Topics to review','Темы для повторения','Takrorlanadigan mavzular'),style:Theme.of(context).textTheme.titleLarge),
      Text(t('Below 70% after at least 3 reviews','Менее 70% при наличии минимум 3 повторений','Kamida 3 takrorlashdan keyin 70% dan past')),
      if(weak.isEmpty)Text(t('No flagged topics yet','Пока нет отмеченных тем','Belgilanmagan')),
      for(final g in weak)ListTile(title:Text(g.name),trailing:Text('${(100*g.accuracy!).round()}%')),
      Text(t('Recent exam results','Последние результаты экзаменов','So‘nggi imtihon natijalari'),style:Theme.of(context).textTheme.titleLarge),
      if(!historyReady)Text(t('History unavailable','История недоступна','Tarix mavjud emas')),
      if(recent.isNotEmpty)SizedBox(height:150,child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
        for(final e in recent)Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:2),child:Column(mainAxisAlignment:MainAxisAlignment.end,children:[
          Text('${e.score.round()}%',style:const TextStyle(fontSize:10)),
          Container(height:e.score*1.1,width:24,decoration:BoxDecoration(color:Theme.of(context).colorScheme.primary,borderRadius:BorderRadius.circular(3))),
        ]))),
      ])),
      if(historyReady&&exams.isEmpty)Text(t('Complete an exam to see results','Завершите экзамен, чтобы увидеть результаты','Natijalarni ko‘rish uchun imtihonni tugating')),
      for(final e in exams.reversed.take(30))ListTile(title:Text(e.subject),subtitle:Text(e.date.toLocal().toString().split('.').first),trailing:Text('${e.correct}/${e.total} · ${e.score.round()}%')),
      if(historyReady&&exams.isNotEmpty)OutlinedButton(onPressed:()async{
        final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(t('Clear exam history?','Очистить историю экзаменов?','Imtihon tarixi o‘chirilsinmi?')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(t('Cancel','Отмена','Bekor qilish'))),TextButton(onPressed:()=>Navigator.pop(c,true),child:Text(t('Clear','Очистить','O‘chirish')))]));
        if(ok==true)await onClear();
      },child:Text(t('Clear exam history','Очистить историю экзаменов','Imtihon tarixini o‘chirish'))),
    ]);
  }
}

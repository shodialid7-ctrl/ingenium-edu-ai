import 'package:flutter/material.dart';
import 'study_core.dart';
import 'study_statistics.dart';
import 'study_backup.dart';
import 'ai_chat.dart';
import 'study_ai.dart';
import 'document_view.dart';
import 'voice_tools.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
void main()=>runApp(const StudyHome());
class StudyHome extends StatefulWidget {
 const StudyHome({super.key});
 @override State<StudyHome> createState()=>_StudyHomeState();
}
class _StudyHomeState extends State<StudyHome>{
 final cards=<StudyCard>[];
 final exams=<ExamRecord>[];
 bool historyReady=false,historyBusy=false;
 Future<void> loadHistory() async {try{final items=await ExamHistory.load();if(mounted)setState((){exams.addAll(items);historyReady=true;});}catch(_){if(mounted)setState(()=>historyReady=false);}}
 Future<void> recordExam(ExamSession session,BuildContext ctx) async {if(!historyReady||historyBusy)return;final item=ExamRecord.completed(session);setState(()=>historyBusy=true);try{final next=[...exams,item];await ExamHistory.save(next);if(mounted)setState((){exams.add(item);if(exams.length>500)exams.removeAt(0);});}catch(_){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Exam history save failed')));}finally{if(mounted)setState(()=>historyBusy=false);}}
 Future<void> clearExams(BuildContext ctx) async {if(!historyReady||historyBusy)return;setState(()=>historyBusy=true);try{await ExamHistory.save([]);if(mounted)setState(()=>exams.clear());}catch(_){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Exam history clear failed')));}finally{if(mounted)setState(()=>historyBusy=false);}}
 final subject=TextEditingController(text:'General'), source=TextEditingController(), answer=TextEditingController();
 bool dark=true;
 String lang='ru';
 Future<void> toggleTheme() async {setState(()=>dark=!dark);final p=await SharedPreferences.getInstance();await p.setBool('dark',dark);}
 String tr(String key)=>lang=='en'?key:translations[key]?[lang=='ru'?0:1]??key;
 static const translations={"General":["Общее","Umumiy"],"Study":["Учёба","Ta’lim"],"Review":["Повторение","Takrorlash"],"Exam":["Экзамен","Imtihon"],"Subject":["Предмет","Fan"],"Question|Answer (one per line)":["Вопрос|Ответ (по одному на строку)","Savol|Javob (har bir qatorda)"],"Import cards":["Импорт карточек","Kartochkalarni import qilish"],"No cards due":["Нет карточек для повторения","Takrorlash uchun kartochka yo‘q"],"Reveal":["Показать ответ","Javobni ko‘rsatish"],"Again":["Повторить","Takrorlash"],"Known":["Знаю","Bilaman"],"Start exam":["Начать экзамен","Imtihonni boshlash"],"Submit":["Ответить","Javob berish"],"Unable to load cards":["Не удалось загрузить карточки","Kartochkalarni yuklab bo‘lmadi"],"Unable to save cards":["Не удалось сохранить карточки","Kartochkalarni saqlab bo‘lmadi"]};
 Future<void> changeLanguage(String value) async {setState(()=>lang=value);try{final p=await SharedPreferences.getInstance();await p.setString('language',value);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Language save failed')));}}
 bool ready=false,cardsLoaded=false;
 Future<void> cardWrites=Future.value();
 @override void initState(){super.initState();load();loadHistory();}
 Future<void> load() async {try{final p=await SharedPreferences.getInstance();dark=p.getBool('dark')??true;lang=p.getString('language')??'ru';if(!['ru','uz','en'].contains(lang))lang='ru';final rows=jsonDecode(p.getString('cards')??'[]') as List;if(rows.length>StudyBackup.maxCards)throw const FormatException('Card limit');final restored=rows.map((v)=>StudyBackup.parseCard(Map<String,dynamic>.from(v as Map))).toList();if(mounted)setState((){cards.addAll(restored);cardsLoaded=true;});}catch(e){if(mounted)setState(()=>cardsLoaded=false);}finally{if(mounted)setState(()=>ready=true);}}
 Future<void> save(){
 final snapshot=jsonEncode(cards.map(StudyBackup.cardJson).toList());
 cardWrites=cardWrites.then((_)async{
   try{final p=await SharedPreferences.getInstance();if(!await p.setString('cards',snapshot))throw StateError('Save failed');}
   catch(_){if(mounted){setState(()=>cardsLoaded=false);}}
 });
 return cardWrites;
 }
 String bt(String en,String ru,String uz)=>lang=='ru'?ru:lang=='uz'?uz:en;
 Future<void> backup(BuildContext context) async {
   if(!cardsLoaded||!historyReady||historyBusy)return;
   bool working=false;
   String? status;
   await showDialog<void>(context:context,barrierDismissible:false,builder:(dialog)=>StatefulBuilder(builder:(ctx,refresh){
     Future<void> run(bool restore) async {
       refresh((){working=true;status=null;});
       try{
         await cardWrites;
         if(!mounted||!cardsLoaded||!historyReady||historyBusy)throw StateError('Data unavailable');
         final current=StudyBackup(List.of(cards),List.of(exams));
         if(!restore){
           final exported=await current.exportFile();
           if(ctx.mounted)refresh(()=>status=exported?bt('Backup saved','Копия сохранена','Nusxa saqlandi'):bt('Cancelled','Отменено','Bekor qilindi'));
         }else{
           final imported=await StudyBackup.pick();
           if(imported==null||!ctx.mounted)return;
           final merged=current.merge(imported);
           final ok=await showDialog<bool>(context:ctx,builder:(c)=>AlertDialog(
             title:Text(bt('Merge backup?','Восстановить копию?','Nusxa tiklansinmi?')),
             content:Text(bt('New cards: ','Новые карточки: ','Yangi kartochkalar: ')+(merged.cards.length-current.cards.length).toString()+'\n'+bt('New exams: ','Новые экзамены: ','Yangi imtihonlar: ')+(merged.exams.length-current.exams.length).toString()+'\n'+bt('Existing progress will be kept.','Текущий прогресс сохранится.','Mavjud natijalar saqlanadi.')),
             actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(bt('Cancel','Отмена','Bekor qilish'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(bt('Restore','Восстановить','Tiklash')))]));
           if(ok!=true||!mounted)return;
           await merged.store();
           if(mounted)setState((){cards..clear()..addAll(merged.cards);exams..clear()..addAll(merged.exams);revealed=false;exam=null;answer.clear();});
           if(ctx.mounted)refresh(()=>status=bt('Backup merged','Копия восстановлена','Nusxa tiklandi'));
         }
       }catch(_){if(ctx.mounted)refresh(()=>status=bt('Backup failed. Check format, limits and storage.','Ошибка копии. Проверьте формат, лимиты и хранилище.','Nusxa xatosi. Format, limit va xotirani tekshiring.'));}
       finally{if(ctx.mounted)refresh(()=>working=false);}
     }
     return PopScope(canPop:!working,child:AlertDialog(
       title:Text(bt('Study backup','Резервная копия','Zaxira nusxasi')),
       content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
         Text(bt('Cards, review progress and exam history. JSON is not encrypted. Keys and chats are excluded.','Карточки, прогресс и история экзаменов. JSON не зашифрован. Ключи и чаты исключены.','Kartochkalar, natijalar va imtihon tarixi. JSON shifrlanmagan. Kalit va chatlar kiritilmaydi.')),
         if(working)const LinearProgressIndicator(),
         FilledButton(onPressed:working?null:()=>run(false),child:Text(bt('Export','Экспорт','Eksport'))),
         OutlinedButton(onPressed:working?null:()=>run(true),child:Text(bt('Restore / merge','Восстановить / объединить','Tiklash / birlashtirish'))),
         if(status!=null)Text(status!),
       ]),
       actions:[TextButton(onPressed:working?null:()=>Navigator.pop(ctx),child:Text(bt('Close','Закрыть','Yopish')))],
     ));
   }));
 }

 int page=1; bool revealed=false; ExamSession? exam;
 @override void dispose(){subject.dispose();source.dispose();answer.dispose();super.dispose();}
 void import(BuildContext ctx){if(!cardsLoaded)return;try{final incoming=importCards(source.text,subject.text);if(cards.length+incoming.length>StudyBackup.maxCards)throw const FormatException('Card limit');setState(()=>cards.addAll(incoming));source.clear();save();}catch(e){ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text(e.toString())));}}
 @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff5269d9),brightness:dark?Brightness.dark:Brightness.light),useMaterial3:true,inputDecorationTheme:const InputDecorationTheme(border:OutlineInputBorder())),home:Builder(builder:buildPage));
 Widget metric(String label,String value)=>Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(value,style:const TextStyle(fontSize:28,fontWeight:FontWeight.bold)),Text(label)]);
 Widget buildPage(BuildContext context){
 if(!ready)return const Scaffold(body:Center(child:CircularProgressIndicator()));
 final due=cards.where((c)=>c.isDue(DateTime.now())).toList();
 final current=due.isEmpty?null:due.first;
 final e=exam;
 final views=<Widget>[AiChat(language:lang),
 ListView(padding:const EdgeInsets.all(20),children:[if(!cardsLoaded)Text(bt('Card storage unavailable. Changes are disabled.','Хранилище карточек недоступно. Изменения отключены.','Kartochka xotirasi mavjud emas.')),Text('LEARN WITHOUT LIMITS',style:Theme.of(context).textTheme.headlineSmall),Card(child:Padding(padding:const EdgeInsets.all(20),child:Wrap(spacing:24,runSpacing:12,children:[metric('Cards',cards.length.toString()),metric('Due',due.length.toString()),metric('Accuracy',cards.fold<int>(0,(a,c)=>a+c.attempts)==0?'—':'${(100*cards.fold<int>(0,(a,c)=>a+c.correct)/cards.fold<int>(0,(a,c)=>a+c.attempts)).round()}%')]))),TextField(controller:subject,decoration:InputDecoration(labelText:tr('Subject'))),TextField(controller:source,maxLines:5,decoration:InputDecoration(labelText:tr('Question|Answer (one per line)'))),FilledButton(onPressed:cardsLoaded?()=>import(context):null,child:Text(tr('Import cards'))),StudyAi(language:lang,exam:false,onAccept:(rows){if(!cardsLoaded||cards.length+rows.length>StudyBackup.maxCards)throw StateError('Card storage unavailable or limit reached');setState(()=>cards.addAll(rows));save();}),for(final c in cards) ListTile(title:Text(c.question),subtitle:Text(c.subject))]),
 ListView(padding:const EdgeInsets.all(20),children:[if(!cardsLoaded) Text(tr('Unable to load cards')) else if(current==null) Text(tr('No cards due')) else ...[Text(current.question),if(revealed) Text(current.answer),SpeakText(text:revealed?current.answer:current.question,language:lang),if(!revealed) FilledButton(onPressed:()=>setState(()=>revealed=true),child:Text(tr('Reveal'))) else Row(children:[Expanded(child:OutlinedButton(onPressed:()=>setState((){current.review(false);revealed=false;save();}),child:Text(tr('Again')))),Expanded(child:FilledButton(onPressed:()=>setState((){current.review(true);revealed=false;save();}),child:Text(tr('Known'))))])]]),
 ListView(padding:const EdgeInsets.all(20),children:[FilledButton(onPressed:cards.isEmpty?null:()=>setState((){exam=ExamSession(cards);answer.clear();}),child:Text(tr('Start exam'))),StudyAi(language:lang,exam:true,onAccept:(rows){setState((){exam=ExamSession(rows);answer.clear();});}),if(e!=null) ...[if(e.finished) Text('Result: ${e.score.toStringAsFixed(1)}%') else ...[Text('Question ${e.index+1}/${e.cards.length}'),Text(e.cards[e.index].question),TextField(controller:answer),SpeakText(text:e.cards[e.index].question,language:lang),OutlinedButton.icon(onPressed:()async{final session=e;final question=e.index;final text=await voiceInput(context,lang);if(mounted&&text!=null&&identical(exam,session)&&session.index==question)answer.text=text;},icon:const Icon(Icons.mic),label:Text(lang=='ru'?'Ответ голосом':lang=='uz'?'Ovozli javob':'Voice answer')),FilledButton(onPressed:historyBusy||!historyReady?null:(){if(e.finished)return;setState((){e.submit(answer.text);answer.clear();});if(e.finished)recordExam(e,context);},child:Text(tr('Submit')))]]]),DocumentView(language:lang),StatisticsView(cards:cards,exams:exams,language:lang,historyReady:historyReady,onClear:()=>clearExams(context))];
 final destinations=[const NavigationDestination(icon:Icon(Icons.chat),label:'AI'),NavigationDestination(icon:Icon(Icons.school),label:tr('Study')),NavigationDestination(icon:Icon(Icons.repeat),label:tr('Review')),NavigationDestination(icon:Icon(Icons.quiz),label:tr('Exam')),NavigationDestination(icon:const Icon(Icons.description),label:lang=='ru'?'Файлы':lang=='uz'?'Fayllar':'Files'),NavigationDestination(icon:const Icon(Icons.bar_chart),label:lang=='ru'?'Стат.':lang=='uz'?'Stat.':'Stats')];
 return Scaffold(appBar:AppBar(title:const Text('INGENIUM EDU AI'),actions:[IconButton(tooltip:bt('Backup','Резервная копия','Zaxira nusxasi'),onPressed:cardsLoaded&&historyReady&&!historyBusy?()=>backup(context):null,icon:const Icon(Icons.backup_outlined)),IconButton(onPressed:toggleTheme,icon:Icon(dark?Icons.light_mode:Icons.dark_mode)),DropdownButton<String>(value:lang,items:const [DropdownMenuItem(value:'ru',child:Text('RU')),DropdownMenuItem(value:'uz',child:Text('UZ')),DropdownMenuItem(value:'en',child:Text('EN'))],onChanged:(v){if(v!=null)changeLanguage(v);})]),body:LayoutBuilder(builder:(context,b)=>b.maxWidth>=800?Row(children:[NavigationRail(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),labelType:NavigationRailLabelType.all,destinations:[const NavigationRailDestination(icon:Icon(Icons.chat),label:Text('AI')),NavigationRailDestination(icon:Icon(Icons.school),label:Text(tr('Study'))),NavigationRailDestination(icon:Icon(Icons.repeat),label:Text(tr('Review'))),NavigationRailDestination(icon:Icon(Icons.quiz),label:Text(tr('Exam'))),NavigationRailDestination(icon:const Icon(Icons.description),label:Text(lang=='ru'?'Файлы':lang=='uz'?'Fayllar':'Files')),NavigationRailDestination(icon:const Icon(Icons.bar_chart),label:Text(lang=='ru'?'Статистика':lang=='uz'?'Statistika':'Stats'))]),Expanded(child:IndexedStack(index:page,children:views))]):IndexedStack(index:page,children:views)),bottomNavigationBar:MediaQuery.sizeOf(context).width<800?NavigationBar(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),destinations:destinations):null);
 }
}

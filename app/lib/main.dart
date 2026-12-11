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
 bool dark=true,glass=true,lowEffects=false;
 String lang='ru';
 Future<void> changeAppearance(String choice,BuildContext ctx) async {
   setState((){if(choice=='light'){dark=false;glass=false;}else if(choice=='dark'){dark=true;glass=false;}else if(choice=='glass'){dark=true;glass=true;}else if(choice=='effects'){lowEffects=!lowEffects;}});
   try{final p=await SharedPreferences.getInstance();await p.setBool('dark',dark);await p.setBool('glass',glass);await p.setBool('lowEffects',lowEffects);}
   catch(_){if(ctx.mounted)ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content:Text(bt('Could not save appearance','Не удалось сохранить оформление','Ko‘rinish saqlanmadi'))));}
 }
 String tr(String key)=>lang=='en'?key:translations[key]?[lang=='ru'?0:1]??key;
 static const translations={"General":["Общее","Umumiy"],"Study":["Учёба","Ta’lim"],"Review":["Повторение","Takrorlash"],"Exam":["Экзамен","Imtihon"],"Subject":["Предмет","Fan"],"Question|Answer (one per line)":["Вопрос|Ответ (по одному на строку)","Savol|Javob (har bir qatorda)"],"Import cards":["Импорт карточек","Kartochkalarni import qilish"],"No cards due":["Нет карточек для повторения","Takrorlash uchun kartochka yo‘q"],"Reveal":["Показать ответ","Javobni ko‘rsatish"],"Again":["Повторить","Takrorlash"],"Known":["Знаю","Bilaman"],"Start exam":["Начать экзамен","Imtihonni boshlash"],"Submit":["Ответить","Javob berish"],"Unable to load cards":["Не удалось загрузить карточки","Kartochkalarni yuklab bo‘lmadi"],"Unable to save cards":["Не удалось сохранить карточки","Kartochkalarni saqlab bo‘lmadi"]};
 Future<void> changeLanguage(String value) async {setState(()=>lang=value);try{final p=await SharedPreferences.getInstance();await p.setString('language',value);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Language save failed')));}}
 bool ready=false,cardsLoaded=false;
 Future<void> cardWrites=Future.value();
 @override void initState(){super.initState();load();loadHistory();}
 Future<void> load() async {try{final p=await SharedPreferences.getInstance();dark=p.getBool('dark')??true;glass=p.getBool('glass')??dark;lowEffects=p.getBool('lowEffects')??false;lang=p.getString('language')??'ru';if(!['ru','uz','en'].contains(lang))lang='ru';final rows=jsonDecode(p.getString('cards')??'[]') as List;if(rows.length>StudyBackup.maxCards)throw const FormatException('Card limit');final restored=rows.map((v)=>StudyBackup.parseCard(Map<String,dynamic>.from(v as Map))).toList();if(mounted)setState((){cards.addAll(restored);cardsLoaded=true;});}catch(e){if(mounted)setState(()=>cardsLoaded=false);}finally{if(mounted)setState(()=>ready=true);}}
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
 @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,theme:appTheme(),home:Builder(builder:buildPage));
 ThemeData appTheme(){
   final base=ColorScheme.fromSeed(seedColor:glass?const Color(0xffa991e9):const Color(0xff5269d9),brightness:dark?Brightness.dark:Brightness.light);
   final scheme=glass?base.copyWith(primary:const Color(0xffffca8a),onPrimary:const Color(0xff302014),primaryContainer:const Color(0xff493e62),onPrimaryContainer:const Color(0xfff7eaff),surface:const Color(0xff191724),surfaceContainer:const Color(0xff2c283b),surfaceContainerLow:const Color(0xff242131),surfaceContainerHigh:const Color(0xff383148)):base;
   return ThemeData(colorScheme:scheme,useMaterial3:true,
     scaffoldBackgroundColor:scheme.surface,
     cardTheme:CardThemeData(elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20),side:BorderSide(color:scheme.outlineVariant.withValues(alpha:0.55))),color:glass&&!lowEffects?scheme.surfaceContainer.withValues(alpha:0.88):scheme.surfaceContainer),
     navigationRailTheme:NavigationRailThemeData(backgroundColor:Colors.transparent,indicatorColor:scheme.primaryContainer),
     navigationBarTheme:NavigationBarThemeData(indicatorColor:scheme.primaryContainer,labelBehavior:NavigationDestinationLabelBehavior.onlyShowSelected),
     appBarTheme:AppBarTheme(backgroundColor:scheme.surface,foregroundColor:scheme.onSurface,elevation:0,scrolledUnderElevation:0),
     inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:scheme.surfaceContainerLow,border:OutlineInputBorder(borderRadius:BorderRadius.circular(12)),contentPadding:const EdgeInsets.all(16)),
     filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size(48,44),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)))),
     outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(minimumSize:const Size(48,44),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)))),
   );
 }
 Widget metric(BuildContext context,IconData icon,String label,String value){
   final theme=Theme.of(context);
   return Card(elevation:0,color:glass&&!lowEffects?theme.colorScheme.surfaceContainer.withValues(alpha:0.86):theme.colorScheme.surfaceContainer,child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
     Icon(icon,color:theme.colorScheme.primary),const SizedBox(height:12),
     Text(value,style:theme.textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w700)),
     Text(label,style:theme.textTheme.bodyMedium),
   ])));
 }
 Widget studyOverview(BuildContext context,int due){
   final t=Theme.of(context);
   final attempts=cards.fold<int>(0,(a,c)=>a+c.attempts);
   final accuracy=attempts==0?'—':'${(100*cards.fold<int>(0,(a,c)=>a+c.correct)/attempts).round()}%';
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     Card(elevation:0,color:t.colorScheme.primaryContainer,child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(bt('YOUR LEARNING SPACE','ТВОЁ ПРОСТРАНСТВО ДЛЯ УЧЁБЫ','SIZNING TA’LIM MAKONINGIZ'),style:t.textTheme.labelMedium?.copyWith(letterSpacing:1.5,color:t.colorScheme.onPrimaryContainer)),
       const SizedBox(height:8),
       Text(bt('Learn without limits','Учись без границ','Chegarasiz o‘rgan'),style:t.textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w700,color:t.colorScheme.onPrimaryContainer)),
       const SizedBox(height:8),
       Text(bt('Build knowledge one session at a time.','Развивай знания шаг за шагом.','Bilimingizni bosqichma-bosqich oshiring.'),style:TextStyle(color:t.colorScheme.onPrimaryContainer)),
       const SizedBox(height:20),
       Wrap(spacing:12,runSpacing:8,children:[
         FilledButton.icon(onPressed:()=>setState(()=>page=2),icon:const Icon(Icons.play_arrow_rounded),label:Text(tr('Review'))),
         OutlinedButton.icon(onPressed:()=>setState(()=>page=0),icon:const Icon(Icons.auto_awesome),label:Text(bt('AI assistant','ИИ-помощник','AI yordamchi'))),
       ]),
     ]))),
     const SizedBox(height:12),
     LayoutBuilder(builder:(ctx,b){
       final items=[
         metric(context,Icons.style_outlined,bt('Cards','Карточки','Kartochkalar'),cards.length.toString()),
         metric(context,Icons.schedule_outlined,bt('Due today','К повторению','Takrorlash'),due.toString()),
         metric(context,Icons.insights_outlined,bt('Accuracy','Точность','Aniqlik'),accuracy),
       ];
       return b.maxWidth>=480?Row(crossAxisAlignment:CrossAxisAlignment.start,children:items.map((w)=>Expanded(child:w)).toList()):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:items);
     }),
     const SizedBox(height:16),
     Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(bt('Learning progress','Прогресс обучения','Ta’lim natijalari'),style:t.textTheme.titleLarge),
       const SizedBox(height:12),
       Text(bt('Reviewed cards','Изученные карточки','O‘rganilgan kartochkalar')+' · '+cards.where((c)=>c.attempts>0).length.toString()+'/'+cards.length.toString()),
       const SizedBox(height:8),
       TweenAnimationBuilder<double>(tween:Tween<double>(begin:0,end:cards.isEmpty?0:cards.where((c)=>c.attempts>0).length/cards.length),duration:lowEffects?Duration.zero:const Duration(milliseconds:350),builder:(context,value,child)=>LinearProgressIndicator(value:value,borderRadius:BorderRadius.circular(8),minHeight:9)),
       const SizedBox(height:12),
       Wrap(spacing:12,runSpacing:8,children:[
         TextButton.icon(onPressed:()=>setState(()=>page=3),icon:const Icon(Icons.quiz_outlined),label:Text(tr('Exam'))),
         TextButton.icon(onPressed:()=>setState(()=>page=4),icon:const Icon(Icons.folder_open),label:Text(bt('Documents','Документы','Hujjatlar'))),
         TextButton.icon(onPressed:()=>setState(()=>page=5),icon:const Icon(Icons.insights),label:Text(bt('Statistics','Статистика','Statistika'))),
       ]),
     ]))),
     const SizedBox(height:24),
     Text(bt('Add study material','Добавить учебный материал','O‘quv materialini qo‘shish'),style:t.textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w600)),
     const SizedBox(height:12),
   ]);
 }
 Widget pageHeading(BuildContext context,String title,String subtitle)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(title,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w700)),
   const SizedBox(height:6),Text(subtitle),const SizedBox(height:20),
 ]);
 Widget reviewPage(BuildContext context,StudyCard? current,int due){
   final t=Theme.of(context);
   return ListView(padding:const EdgeInsets.all(24),children:[
     pageHeading(context,tr('Review'),bt('Build long-term memory at your own pace.','Закрепляй знания в своём темпе.','Bilimni o‘z sur’atingizda mustahkamlang.')),
     if(!cardsLoaded)Text(tr('Unable to load cards')) else if(current==null)
       Card(child:Padding(padding:const EdgeInsets.all(28),child:Column(children:[Icon(Icons.check_circle_outline,size:52,color:t.colorScheme.primary),const SizedBox(height:12),Text(tr('No cards due'),style:t.textTheme.titleLarge),const SizedBox(height:12),OutlinedButton(onPressed:()=>setState(()=>page=1),child:Text(tr('Study')))])))
     else Card(child:Padding(padding:const EdgeInsets.all(28),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Text(current.subject+'  •  '+bt('Remaining','Осталось','Qoldi')+': $due',style:t.textTheme.labelLarge?.copyWith(color:t.colorScheme.primary)),
       const SizedBox(height:24),
       SelectableText(current.question,style:t.textTheme.headlineSmall),
       const SizedBox(height:20),
       if(revealed)...[const Divider(),Text(bt('Answer','Ответ','Javob'),style:t.textTheme.labelLarge),const SizedBox(height:8),SelectableText(current.answer,style:t.textTheme.titleMedium),const SizedBox(height:20)],
       SpeakText(text:revealed?current.answer:current.question,language:lang),
       const SizedBox(height:12),
       if(!revealed)FilledButton.icon(onPressed:()=>setState(()=>revealed=true),icon:const Icon(Icons.visibility_outlined),label:Text(tr('Reveal'))) else Row(children:[
         Expanded(child:OutlinedButton(onPressed:()=>setState((){current.review(false);revealed=false;save();}),child:Text(tr('Again')))),
         const SizedBox(width:12),
         Expanded(child:FilledButton(onPressed:()=>setState((){current.review(true);revealed=false;save();}),child:Text(tr('Known')))),
       ]),
     ]))),
   ]);
 }
 Widget examPage(BuildContext context,ExamSession? e){
   final t=Theme.of(context);
   return ListView(padding:const EdgeInsets.all(24),children:[
     pageHeading(context,tr('Exam'),bt('Test what you know and track your results.','Проверь знания и следи за результатами.','Bilimingizni sinang va natijalarni kuzating.')),
     if(e==null||e.finished) ...[
       if(e!=null)Card(child:Padding(padding:const EdgeInsets.all(24),child:Column(children:[Icon(Icons.emoji_events_outlined,size:48,color:t.colorScheme.primary),const SizedBox(height:10),Text('${e.score.toStringAsFixed(1)}%',style:t.textTheme.displaySmall),Text(bt('Exam result','Результат экзамена','Imtihon natijasi'))]))),
       FilledButton.icon(onPressed:!cardsLoaded||cards.isEmpty?null:()=>setState((){exam=ExamSession(cards);answer.clear();}),icon:const Icon(Icons.play_arrow),label:Text(tr('Start exam'))),
       const SizedBox(height:16),
       StudyAi(language:lang,exam:true,onAccept:(rows){setState((){exam=ExamSession(rows);answer.clear();});}),
     ] else Card(child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Text('${bt('Question','Вопрос','Savol')} ${e.index+1}/${e.cards.length}',style:t.textTheme.labelLarge),
       const SizedBox(height:8),LinearProgressIndicator(value:e.index/e.cards.length,borderRadius:BorderRadius.circular(8)),
       const SizedBox(height:24),SelectableText(e.cards[e.index].question,style:t.textTheme.headlineSmall),const SizedBox(height:20),
       TextField(controller:answer,decoration:InputDecoration(labelText:bt('Your answer','Ваш ответ','Javobingiz'))),
       const SizedBox(height:12),
       SpeakText(text:e.cards[e.index].question,language:lang),
       OutlinedButton.icon(onPressed:()async{final session=e;final question=e.index;final text=await voiceInput(context,lang);if(mounted&&text!=null&&identical(exam,session)&&session.index==question)answer.text=text;},icon:const Icon(Icons.mic),label:Text(bt('Voice answer','Ответ голосом','Ovozli javob'))),
       const SizedBox(height:12),
       if(!historyReady)Text(bt('Exam history unavailable','История экзаменов недоступна','Imtihon tarixi mavjud emas')),
       FilledButton(onPressed:historyBusy||!historyReady?null:(){if(e.finished)return;setState((){e.submit(answer.text);answer.clear();});if(e.finished)recordExam(e,context);},child:Text(tr('Submit'))),
       TextButton(onPressed:()async{final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(bt('End this exam?','Завершить этот экзамен?','Imtihonni tugatish kerakmi?')),content:Text(bt('Unfinished progress is not saved.','Незавершённый результат не сохраняется.','Tugallanmagan natija saqlanmaydi.')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(bt('Continue','Продолжить','Davom etish'))),TextButton(onPressed:()=>Navigator.pop(c,true),child:Text(bt('End','Завершить','Tugatish')))]));if(ok==true&&mounted)setState((){exam=null;answer.clear();});},child:Text(bt('End exam','Завершить экзамен','Imtihonni tugatish'))),
     ]))),
   ]);
 }
 Widget buildPage(BuildContext context){
 if(!ready)return const Scaffold(body:Center(child:CircularProgressIndicator()));
 final due=cards.where((c)=>c.isDue(DateTime.now())).toList();
 final current=due.isEmpty?null:due.first;
 final e=exam;
 final views=<Widget>[AiChat(language:lang),
 ListView(padding:const EdgeInsets.all(20),children:[if(!cardsLoaded)Text(bt('Card storage unavailable. Changes are disabled.','Хранилище карточек недоступно. Изменения отключены.','Kartochka xotirasi mavjud emas.')),studyOverview(context,due.length),TextField(controller:subject,decoration:InputDecoration(labelText:tr('Subject'),prefixIcon:const Icon(Icons.folder_outlined))),const SizedBox(height:12),TextField(controller:source,maxLines:5,decoration:InputDecoration(labelText:tr('Question|Answer (one per line)'))),const SizedBox(height:12),FilledButton.icon(onPressed:cardsLoaded?()=>import(context):null,icon:const Icon(Icons.add),label:Text(tr('Import cards'))),const SizedBox(height:16),StudyAi(language:lang,exam:false,onAccept:(rows){if(!cardsLoaded||cards.length+rows.length>StudyBackup.maxCards)throw StateError('Card storage unavailable or limit reached');setState(()=>cards.addAll(rows));save();}),if(cards.length>50)Text(bt('Showing first 50 cards. All cards remain available in review and exams.','Показаны первые 50 карточек. Все доступны для повторения и экзаменов.','Birinchi 50 kartochka ko‘rsatilgan. Hammasi takrorlash va imtihonlarda mavjud.')),for(final c in cards.take(50)) ListTile(title:Text(c.question,maxLines:3,overflow:TextOverflow.ellipsis),subtitle:Text(c.subject))]),
 reviewPage(context,current,due.length),
 examPage(context,e),DocumentView(language:lang),StatisticsView(cards:cards,exams:exams,language:lang,historyReady:historyReady,onClear:()=>clearExams(context))];
 final destinations=[const NavigationDestination(icon:Icon(Icons.chat),label:'AI'),NavigationDestination(icon:Icon(Icons.school),label:tr('Study')),NavigationDestination(icon:Icon(Icons.repeat),label:tr('Review')),NavigationDestination(icon:Icon(Icons.quiz),label:tr('Exam')),NavigationDestination(icon:const Icon(Icons.description),label:lang=='ru'?'Файлы':lang=='uz'?'Fayllar':'Files'),NavigationDestination(icon:const Icon(Icons.bar_chart),label:lang=='ru'?'Стат.':lang=='uz'?'Stat.':'Stats')];
 return Scaffold(appBar:AppBar(title:const Text('INGENIUM EDU AI'),actions:[IconButton(tooltip:bt('Backup','Резервная копия','Zaxira nusxasi'),onPressed:cardsLoaded&&historyReady&&!historyBusy?()=>backup(context):null,icon:const Icon(Icons.backup_outlined)),PopupMenuButton<String>(tooltip:bt('Appearance','Оформление','Ko‘rinish'),icon:const Icon(Icons.palette_outlined),onSelected:(value)=>changeAppearance(value,context),itemBuilder:(_)=>[
 CheckedPopupMenuItem(value:'glass',checked:glass,child:Text('Glass')),
 CheckedPopupMenuItem(value:'dark',checked:dark&&!glass,child:Text(bt('Dark','Тёмная','Qorong‘i'))),
 CheckedPopupMenuItem(value:'light',checked:!dark&&!glass,child:Text(bt('Light','Светлая','Yorug‘'))),
 CheckedPopupMenuItem(value:'effects',checked:lowEffects,child:Text(bt('Low effects','Облегчённый режим','Yengil rejim'))),
 ]),DropdownButton<String>(value:lang,items:const [DropdownMenuItem(value:'ru',child:Text('RU')),DropdownMenuItem(value:'uz',child:Text('UZ')),DropdownMenuItem(value:'en',child:Text('EN'))],onChanged:(v){if(v!=null)changeLanguage(v);})]),body:DecoratedBox(decoration:BoxDecoration(gradient:glass&&!lowEffects?const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xff201b32),Color(0xff302536),Color(0xff181722)],stops:[0,0.45,1]):null),child:LayoutBuilder(builder:(context,b)=>b.maxWidth>=800?Row(children:[NavigationRail(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),extended:b.maxWidth>=1050,minExtendedWidth:220,labelType:b.maxWidth>=1050?NavigationRailLabelType.none:NavigationRailLabelType.all,leading:Padding(padding:const EdgeInsets.symmetric(vertical:16),child:Icon(Icons.school_outlined,color:Theme.of(context).colorScheme.primary,size:28)),destinations:[const NavigationRailDestination(icon:Icon(Icons.chat),label:Text('AI')),NavigationRailDestination(icon:Icon(Icons.school),label:Text(tr('Study'))),NavigationRailDestination(icon:Icon(Icons.repeat),label:Text(tr('Review'))),NavigationRailDestination(icon:Icon(Icons.quiz),label:Text(tr('Exam'))),NavigationRailDestination(icon:const Icon(Icons.description),label:Text(lang=='ru'?'Файлы':lang=='uz'?'Fayllar':'Files')),NavigationRailDestination(icon:const Icon(Icons.bar_chart),label:Text(lang=='ru'?'Статистика':lang=='uz'?'Statistika':'Stats'))]),const VerticalDivider(width:1),Expanded(child:IndexedStack(index:page,children:views))]):IndexedStack(index:page,children:views))),bottomNavigationBar:MediaQuery.sizeOf(context).width<800?NavigationBar(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),destinations:destinations):null);
 }
}

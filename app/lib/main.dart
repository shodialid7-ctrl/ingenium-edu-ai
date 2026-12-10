import 'package:flutter/material.dart';
import 'study_core.dart';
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
 final subject=TextEditingController(text:'General'), source=TextEditingController(), answer=TextEditingController();
 bool dark=true;
 String lang='ru';
 Future<void> toggleTheme() async {setState(()=>dark=!dark);final p=await SharedPreferences.getInstance();await p.setBool('dark',dark);}
 String tr(String key)=>lang=='en'?key:translations[key]?[lang=='ru'?0:1]??key;
 static const translations={"General":["Общее","Umumiy"],"Study":["Учёба","Ta’lim"],"Review":["Повторение","Takrorlash"],"Exam":["Экзамен","Imtihon"],"Subject":["Предмет","Fan"],"Question|Answer (one per line)":["Вопрос|Ответ (по одному на строку)","Savol|Javob (har bir qatorda)"],"Import cards":["Импорт карточек","Kartochkalarni import qilish"],"No cards due":["Нет карточек для повторения","Takrorlash uchun kartochka yo‘q"],"Reveal":["Показать ответ","Javobni ko‘rsatish"],"Again":["Повторить","Takrorlash"],"Known":["Знаю","Bilaman"],"Start exam":["Начать экзамен","Imtihonni boshlash"],"Submit":["Ответить","Javob berish"],"Unable to load cards":["Не удалось загрузить карточки","Kartochkalarni yuklab bo‘lmadi"],"Unable to save cards":["Не удалось сохранить карточки","Kartochkalarni saqlab bo‘lmadi"]};
 Future<void> changeLanguage(String value) async {setState(()=>lang=value);try{final p=await SharedPreferences.getInstance();await p.setString('language',value);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Language save failed')));}}
 bool ready=false;
 @override void initState(){super.initState();load();}
 Future<void> load() async {try{final p=await SharedPreferences.getInstance();dark=p.getBool('dark')??true;lang=p.getString('language')??'ru';if(!['ru','uz','en'].contains(lang))lang='ru';final rows=jsonDecode(p.getString('cards')??'[]') as List;final restored=rows.map((v)=>StudyCard(question:v['q'],answer:v['a'],subject:v['s'])..attempts=v['attempts']..correct=v['correct']..streak=v['streak']..due=DateTime.parse(v['due'])).toList();if(mounted)setState(()=>cards.addAll(restored));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to load cards')));}finally{if(mounted)setState(()=>ready=true);}}
 Future<void> save() async {try{final p=await SharedPreferences.getInstance();await p.setString('cards',jsonEncode(cards.map((c)=>{'q':c.question,'a':c.answer,'s':c.subject,'attempts':c.attempts,'correct':c.correct,'streak':c.streak,'due':c.due.toIso8601String()}).toList()));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to save cards')));}}
 int page=1; bool revealed=false; ExamSession? exam;
 @override void dispose(){subject.dispose();source.dispose();answer.dispose();super.dispose();}
 void import(){try{final incoming=importCards(source.text,subject.text);setState(()=>cards.addAll(incoming));source.clear();save();}catch(e){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
 @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff5269d9),brightness:dark?Brightness.dark:Brightness.light),useMaterial3:true,inputDecorationTheme:const InputDecorationTheme(border:OutlineInputBorder())),home:Builder(builder:buildPage));
 Widget metric(String label,String value)=>Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(value,style:const TextStyle(fontSize:28,fontWeight:FontWeight.bold)),Text(label)]);
 Widget buildPage(BuildContext context){
 if(!ready)return const Scaffold(body:Center(child:CircularProgressIndicator()));
 final due=cards.where((c)=>c.isDue(DateTime.now())).toList();
 final current=due.isEmpty?null:due.first;
 final e=exam;
 final views=<Widget>[AiChat(language:lang),
 ListView(padding:const EdgeInsets.all(20),children:[Text('LEARN WITHOUT LIMITS',style:Theme.of(context).textTheme.headlineSmall),Card(child:Padding(padding:const EdgeInsets.all(20),child:Wrap(spacing:24,runSpacing:12,children:[metric('Cards',cards.length.toString()),metric('Due',due.length.toString()),metric('Accuracy',cards.fold<int>(0,(a,c)=>a+c.attempts)==0?'—':'${(100*cards.fold<int>(0,(a,c)=>a+c.correct)/cards.fold<int>(0,(a,c)=>a+c.attempts)).round()}%')]))),TextField(controller:subject,decoration:InputDecoration(labelText:tr('Subject'))),TextField(controller:source,maxLines:5,decoration:InputDecoration(labelText:tr('Question|Answer (one per line)'))),FilledButton(onPressed:import,child:Text(tr('Import cards'))),StudyAi(language:lang,exam:false,onAccept:(rows){setState(()=>cards.addAll(rows));save();}),for(final c in cards) ListTile(title:Text(c.question),subtitle:Text(c.subject))]),
 ListView(padding:const EdgeInsets.all(20),children:[if(current==null) Text(tr('No cards due')) else ...[Text(current.question),if(revealed) Text(current.answer),SpeakText(text:revealed?current.answer:current.question,language:lang),if(!revealed) FilledButton(onPressed:()=>setState(()=>revealed=true),child:Text(tr('Reveal'))) else Row(children:[Expanded(child:OutlinedButton(onPressed:()=>setState((){current.review(false);revealed=false;save();}),child:Text(tr('Again')))),Expanded(child:FilledButton(onPressed:()=>setState((){current.review(true);revealed=false;save();}),child:Text(tr('Known'))))])]]),
 ListView(padding:const EdgeInsets.all(20),children:[FilledButton(onPressed:cards.isEmpty?null:()=>setState((){exam=ExamSession(cards);answer.clear();}),child:Text(tr('Start exam'))),StudyAi(language:lang,exam:true,onAccept:(rows){setState((){exam=ExamSession(rows);answer.clear();});}),if(e!=null) ...[if(e.finished) Text('Result: ${e.score.toStringAsFixed(1)}%') else ...[Text('Question ${e.index+1}/${e.cards.length}'),Text(e.cards[e.index].question),TextField(controller:answer),SpeakText(text:e.cards[e.index].question,language:lang),OutlinedButton.icon(onPressed:()async{final session=e;final question=e.index;final text=await voiceInput(context,lang);if(mounted&&text!=null&&identical(exam,session)&&session.index==question)answer.text=text;},icon:const Icon(Icons.mic),label:Text(lang=='ru'?'Ответ голосом':lang=='uz'?'Ovozli javob':'Voice answer')),FilledButton(onPressed:()=>setState((){e.submit(answer.text);answer.clear();}),child:Text(tr('Submit')))]]]),DocumentView(language:lang)];
 final destinations=[const NavigationDestination(icon:Icon(Icons.chat),label:'AI'),NavigationDestination(icon:Icon(Icons.school),label:tr('Study')),NavigationDestination(icon:Icon(Icons.repeat),label:tr('Review')),NavigationDestination(icon:Icon(Icons.quiz),label:tr('Exam')),NavigationDestination(icon:const Icon(Icons.description),label:lang=='ru'?'Файлы':lang=='uz'?'Fayllar':'Files')];
 return Scaffold(appBar:AppBar(title:const Text('INGENIUM EDU AI'),actions:[IconButton(onPressed:toggleTheme,icon:Icon(dark?Icons.light_mode:Icons.dark_mode)),DropdownButton<String>(value:lang,items:const [DropdownMenuItem(value:'ru',child:Text('RU')),DropdownMenuItem(value:'uz',child:Text('UZ')),DropdownMenuItem(value:'en',child:Text('EN'))],onChanged:(v){if(v!=null)changeLanguage(v);})]),body:LayoutBuilder(builder:(context,b)=>b.maxWidth>=800?Row(children:[NavigationRail(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),labelType:NavigationRailLabelType.all,destinations:[const NavigationRailDestination(icon:Icon(Icons.chat),label:Text('AI')),NavigationRailDestination(icon:Icon(Icons.school),label:Text(tr('Study'))),NavigationRailDestination(icon:Icon(Icons.repeat),label:Text(tr('Review'))),NavigationRailDestination(icon:Icon(Icons.quiz),label:Text(tr('Exam'))),NavigationRailDestination(icon:const Icon(Icons.description),label:Text(lang=='ru'?'Файлы':lang=='uz'?'Fayllar':'Files'))]),Expanded(child:IndexedStack(index:page,children:views))]):IndexedStack(index:page,children:views)),bottomNavigationBar:MediaQuery.sizeOf(context).width<800?NavigationBar(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),destinations:destinations):null);
 }
}

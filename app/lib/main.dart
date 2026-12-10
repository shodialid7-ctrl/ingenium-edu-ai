import 'package:flutter/material.dart';
import 'study_core.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
void main()=>runApp(const MaterialApp(home:StudyHome(),debugShowCheckedModeBanner:false));
class StudyHome extends StatefulWidget {
 const StudyHome({super.key});
 @override State<StudyHome> createState()=>_StudyHomeState();
}
class _StudyHomeState extends State<StudyHome>{
 final cards=<StudyCard>[];
 final subject=TextEditingController(text:'General'), source=TextEditingController(), answer=TextEditingController();
 bool ready=false;
 @override void initState(){super.initState();load();}
 Future<void> load() async {try{final p=await SharedPreferences.getInstance();final rows=jsonDecode(p.getString('cards')??'[]') as List;final restored=rows.map((v)=>StudyCard(question:v['q'],answer:v['a'],subject:v['s'])..attempts=v['attempts']..correct=v['correct']..streak=v['streak']..due=DateTime.parse(v['due'])).toList();if(mounted)setState(()=>cards.addAll(restored));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to load cards')));}finally{if(mounted)setState(()=>ready=true);}}
 Future<void> save() async {try{final p=await SharedPreferences.getInstance();await p.setString('cards',jsonEncode(cards.map((c)=>{'q':c.question,'a':c.answer,'s':c.subject,'attempts':c.attempts,'correct':c.correct,'streak':c.streak,'due':c.due.toIso8601String()}).toList()));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to save cards')));}}
 int page=0; bool revealed=false; ExamSession? exam;
 @override void dispose(){subject.dispose();source.dispose();answer.dispose();super.dispose();}
 void import(){try{final incoming=importCards(source.text,subject.text);setState(()=>cards.addAll(incoming));source.clear();save();}catch(e){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
 @override Widget build(BuildContext context){
 if(!ready)return const Scaffold(body:Center(child:CircularProgressIndicator()));
 final due=cards.where((c)=>c.isDue(DateTime.now())).toList();
 final current=due.isEmpty?null:due.first;
 final e=exam;
 final views=<Widget>[
 ListView(padding:const EdgeInsets.all(20),children:[Text('LEARN WITHOUT LIMITS',style:Theme.of(context).textTheme.headlineSmall),Text('Cards: ${cards.length} · Due: ${due.length}'),TextField(controller:subject,decoration:const InputDecoration(labelText:'Subject')),TextField(controller:source,maxLines:5,decoration:const InputDecoration(labelText:'Question|Answer (one per line)')),FilledButton(onPressed:import,child:const Text('Import cards')),for(final c in cards) ListTile(title:Text(c.question),subtitle:Text(c.subject))]),
 ListView(padding:const EdgeInsets.all(20),children:[if(current==null) const Text('No cards due') else ...[Text(current.question),if(revealed) Text(current.answer),if(!revealed) FilledButton(onPressed:()=>setState(()=>revealed=true),child:const Text('Reveal')) else Row(children:[Expanded(child:OutlinedButton(onPressed:()=>setState((){current.review(false);revealed=false;save();}),child:const Text('Again'))),Expanded(child:FilledButton(onPressed:()=>setState((){current.review(true);revealed=false;save();}),child:const Text('Known')))])]]),
 ListView(padding:const EdgeInsets.all(20),children:[FilledButton(onPressed:cards.isEmpty?null:()=>setState((){exam=ExamSession(cards);answer.clear();}),child:const Text('Start exam')),if(e!=null) ...[if(e.finished) Text('Result: ${e.score.toStringAsFixed(1)}%') else ...[Text('Question ${e.index+1}/${e.cards.length}'),Text(e.cards[e.index].question),TextField(controller:answer),FilledButton(onPressed:()=>setState((){e.submit(answer.text);answer.clear();}),child:const Text('Submit'))]]])];
 final destinations=const [NavigationDestination(icon:Icon(Icons.school),label:'Study'),NavigationDestination(icon:Icon(Icons.repeat),label:'Review'),NavigationDestination(icon:Icon(Icons.quiz),label:'Exam')];
 return Scaffold(appBar:AppBar(title:const Text('INGENIUM EDU AI')),body:LayoutBuilder(builder:(context,b)=>b.maxWidth>=800?Row(children:[NavigationRail(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),labelType:NavigationRailLabelType.all,destinations:const [NavigationRailDestination(icon:Icon(Icons.school),label:Text('Study')),NavigationRailDestination(icon:Icon(Icons.repeat),label:Text('Review')),NavigationRailDestination(icon:Icon(Icons.quiz),label:Text('Exam'))]),Expanded(child:views[page])]):views[page]),bottomNavigationBar:MediaQuery.sizeOf(context).width<800?NavigationBar(selectedIndex:page,onDestinationSelected:(i)=>setState(()=>page=i),destinations:destinations):null);
 }
}

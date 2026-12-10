import 'package:flutter/material.dart';
void main()=>runApp(const Ingenium());
class Ingenium extends StatelessWidget {
 const Ingenium({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(title:'INGENIUM EDU AI',theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:Colors.deepPurple,brightness:Brightness.dark),useMaterial3:true),home:const Study());
}
class Study extends StatefulWidget {
 const Study({super.key});
 @override State<Study> createState()=>_StudyState();
}
class _StudyState extends State<Study>{
 final input=TextEditingController();final messages=<String>[];
 @override void dispose(){input.dispose();super.dispose();}
 void send(){final t=input.text.trim();if(t.isEmpty)return;setState((){messages.add('You: $t');messages.add('Demo: AI provider not connected.');input.clear();});}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('INGENIUM EDU AI')),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:Column(children:[const Padding(padding:EdgeInsets.all(16),child:Text('LEARN WITHOUT LIMITS • DEMO')),Expanded(child:ListView.builder(itemCount:messages.length,itemBuilder:(context,i)=>Card(child:Padding(padding:const EdgeInsets.all(16),child:Text(messages[i]))))),Padding(padding:const EdgeInsets.all(16),child:Row(children:[Expanded(child:TextField(controller:input,onSubmitted:(_)=>send(),decoration:const InputDecoration(hintText:'Ask a study question'))),IconButton(onPressed:send,icon:const Icon(Icons.send))]))])))));
}

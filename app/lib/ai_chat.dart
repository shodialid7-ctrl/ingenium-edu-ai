import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_engine.dart';

class AiChat extends StatefulWidget {
  final String language;
  const AiChat({super.key, required this.language});
  @override State<AiChat> createState() => _AiChatState();
}
class _AiChatState extends State<AiChat> {
  final endpoint = TextEditingController(text:'http://127.0.0.1:11434/v1/chat/completions');
  final token = TextEditingController(), prompt = TextEditingController(), model = TextEditingController();
  final messages = <String>[];
  AiProvider provider = AiProvider.offline;
  bool busy = false, consent = false, ready = false;
  String? error;
  @override void initState(){super.initState();restore();}
  Future<void> restore() async {
    try {
      final p=await SharedPreferences.getInstance();
      final saved=p.getStringList('ai_history')??[];
      if(mounted)setState(()=>messages.addAll(saved));
    } catch (_) {if(mounted)setState(()=>error='History could not be loaded');}
    finally {if(mounted)setState(()=>ready=true);}
  }
  Future<void> persist() async {
    final p=await SharedPreferences.getInstance();
    await p.setStringList('ai_history',messages.length>100?messages.sublist(messages.length-100):List.of(messages));
  }
  Future<void> clearHistory() async {
    setState(()=>messages.clear());
    try{await persist();}catch(_){if(mounted)setState(()=>error='History could not be cleared from storage');}
  }
  void selectProvider(AiProvider? value){
    if(value==null)return;
    setState((){provider=value;token.clear();model.clear();consent=false;error=null;});
  }
  @override void dispose(){endpoint.dispose();token.dispose();prompt.dispose();model.dispose();super.dispose();}
  Future<void> send() async {
    if(!ready||busy||!consent||provider==AiProvider.offline)return;
    final message=prompt.text.trim();
    if(message.isEmpty||model.text.trim().isEmpty||(provider!=AiProvider.local&&token.text.trim().isEmpty)){
      setState(()=>error='Enter message, model and required key');return;
    }
    final selected=provider, selectedModel=model.text.trim(), key=token.text, url=endpoint.text.trim();
    setState((){busy=true;error=null;consent=false;});
    try{
      final reply=await AiEngine.ask(provider:selected,model:selectedModel,message:message,
          language:widget.language,consent:true,apiKey:key,localUrl:url);
      if(!mounted)return;
      setState((){messages.add('You: $message');messages.add('${selected.name}: $reply');prompt.clear();});
      await persist();
    }catch(_){if(mounted)setState(()=>error='Request or history save failed. Check model, connection and credentials.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(20),children:[
    if(!ready)const LinearProgressIndicator(),
    DropdownButton<AiProvider>(value:provider,items:AiProvider.values.map((p)=>DropdownMenuItem(value:p,child:Text(p.name))).toList(),onChanged:busy?null:selectProvider),
    if(provider==AiProvider.offline)const Text('AI disabled. Study and exams remain available offline.'),
    if(provider!=AiProvider.offline)...[
      TextField(controller:model,enabled:!busy,decoration:const InputDecoration(labelText:'Exact model ID')),
      if(provider==AiProvider.local)
        TextField(controller:endpoint,enabled:!busy,decoration:const InputDecoration(labelText:'Loopback endpoint'))
      else
        TextField(controller:token,enabled:!busy,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Your API key (session only)')),
      TextField(controller:prompt,enabled:!busy,maxLength:4000,maxLines:3,onChanged:(_){if(consent)setState(()=>consent=false);}),
      CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v??false),title:Text(provider==AiProvider.local?'Send this message to your local engine.':'Send this message to ${provider.name}. Provider fees and data processing may apply.')),
      FilledButton(onPressed:busy||!consent||!ready?null:send,child:Text(busy?'Loading…':'Send')),
    ],
    if(error!=null)Text(error!),
    TextButton(onPressed:busy||!ready?null:clearHistory,child:const Text('Clear local history')),
    const Text('History is stored locally without encryption. Avoid sensitive information.'),
    for(final message in messages)Card(child:Padding(padding:const EdgeInsets.all(12),child:SelectableText(message))),
  ]);
}

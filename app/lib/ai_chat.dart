import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AiChat extends StatefulWidget {
 final String language;
 const AiChat({super.key,required this.language});
 @override State<AiChat> createState()=>_AiChatState();
}
class _AiChatState extends State<AiChat>{
 final endpoint=TextEditingController(), token=TextEditingController(), prompt=TextEditingController();
 final messages=<String>[];
 String provider='gemini';
 bool busy=false, consent=false, ready=false;
 @override void initState(){super.initState();restore();}
 Future<void> restore() async {try{final p=await SharedPreferences.getInstance();final saved=p.getStringList('ai_history')??[];if(mounted)setState(()=>messages.addAll(saved));}finally{if(mounted)setState(()=>ready=true);}}
 Future<void> persist() async {final p=await SharedPreferences.getInstance();await p.setStringList('ai_history',messages.length>100?messages.sublist(messages.length-100):List.of(messages));}
 Future<void> clearHistory() async {setState(()=>messages.clear());await persist();}
 @override void dispose(){endpoint.dispose();token.dispose();prompt.dispose();super.dispose();}
 Future<void> send() async {
  final message=prompt.text.trim();
  final uri=Uri.tryParse(endpoint.text.trim());
  if(!ready||busy||!consent||message.isEmpty||message.length>4000||uri==null||uri.scheme!='https'||uri.host.isEmpty||uri.userInfo.isNotEmpty||token.text.isEmpty)return;
  setState((){busy=true;messages.add(message);prompt.clear();});
  final client=HttpClient()..connectionTimeout=const Duration(seconds:15);
  try{
   final req=await client.postUrl(uri.resolve('/chat'));
   req.followRedirects=false;
   req.headers.contentType=ContentType.json;
   req.headers.set('Authorization','Bearer ${token.text}');
   req.write(jsonEncode({'message':message,'provider':provider,'language':widget.language,'consent':true}));
   final res=await req.close().timeout(const Duration(seconds:45));
   if(res.statusCode!=200)throw Exception('HTTP ${res.statusCode}');
   final data=await res.transform(utf8.decoder).join().timeout(const Duration(seconds:15));
   final reply=jsonDecode(data)['reply'] as String;
   if(mounted)setState(()=>messages.add(reply));if(mounted)await persist();
  }catch(e){if(mounted)setState(()=>messages.add('Request failed. Check server and credentials.'));}
  finally{client.close(force:true);if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(20),children:[
 if(!ready) const LinearProgressIndicator(),
 TextButton(onPressed:busy||!ready?null:clearHistory,child:const Text('Clear local history')),
 const Text('Chat history is stored locally without encryption. Do not enter sensitive information.'),
 TextField(controller:endpoint,decoration:const InputDecoration(labelText:'HTTPS server URL')),
 TextField(controller:token,obscureText:true,decoration:const InputDecoration(labelText:'Access token')),
 DropdownButton<String>(value:provider,items:const ['gemini','deepseek','openai'].map((p)=>DropdownMenuItem(value:p,child:Text(p))).toList(),onChanged:busy?null:(v)=>setState(()=>provider=v!)),
 CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v??false),title:const Text('Allow sending this message to the configured server and AI provider. Charges may apply.')),
 for(final message in messages) Card(child:Padding(padding:const EdgeInsets.all(12),child:SelectableText(message))),
 TextField(controller:prompt,maxLength:4000,maxLines:3),
 FilledButton(onPressed:busy||!consent?null:send,child:Text(busy?'Loading…':'Send'))
 ]);
}

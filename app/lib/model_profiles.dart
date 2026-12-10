import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_engine.dart';

class ModelProfile {
  final String name,model,endpoint;
  final AiProvider provider;
  const ModelProfile(this.name,this.provider,this.model,this.endpoint);
  Map<String,String> toJson()=>{'name':name,'provider':provider.name,'model':model,'endpoint':endpoint};
  factory ModelProfile.fromJson(Map<String,dynamic> json){
    final p=ModelProfile(json['name'] as String,AiProvider.values.byName(json['provider'] as String),json['model'] as String,json['endpoint'] as String);
    p.validate();return p;
  }
  void validate(){
    if(name.trim().isEmpty||name.length>80||provider==AiProvider.offline||
       !RegExp(r'^[a-zA-Z0-9_.:/-]{1,150}$').hasMatch(model))throw const FormatException('Invalid profile');
    if(provider==AiProvider.gemini&&!RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(model))throw const FormatException('Invalid Gemini model');
    if(provider==AiProvider.local){
      final u=Uri.parse(endpoint);
      if(!['http','https'].contains(u.scheme)||!['127.0.0.1','::1'].contains(u.host)||
        u.userInfo.isNotEmpty||u.hasQuery||u.hasFragment||u.path!='/v1/chat/completions')throw const FormatException('Invalid loopback endpoint');
    }else if(endpoint.isNotEmpty){throw const FormatException('Cloud endpoints are fixed');}
  }
}

class ModelProfiles {
  static const storageKey='ai_model_profiles_v1';
  static Future<List<ModelProfile>> load() async {
    final prefs=await SharedPreferences.getInstance();
    final raw=prefs.getString(storageKey);
    if(raw==null)return [];
    final data=jsonDecode(raw) as List;
    if(data.length>50)throw const FormatException('Too many profiles');
    return data.map((p)=>ModelProfile.fromJson(Map<String,dynamic>.from(p as Map))).toList();
  }
  static Future<void> save(List<ModelProfile> profiles) async {
    if(profiles.length>50)throw const FormatException('Profile limit');
    for(final p in profiles){p.validate();}
    final prefs=await SharedPreferences.getInstance();
    if(!await prefs.setString(storageKey,jsonEncode(profiles.map((p)=>p.toJson()).toList())))throw StateError('Save failed');
  }
}

Future<ModelProfile?> selectModelProfile(BuildContext context,String language) =>
  showDialog<ModelProfile>(context:context,builder:(_)=>_ProfileDialog(language:language));

class _ProfileDialog extends StatefulWidget{
  final String language;
  const _ProfileDialog({required this.language});
  @override State<_ProfileDialog> createState()=>_ProfileDialogState();
}
class _ProfileDialogState extends State<_ProfileDialog>{
  final name=TextEditingController(),model=TextEditingController();
  final endpoint=TextEditingController(text:'http://127.0.0.1:11434/v1/chat/completions');
  AiProvider provider=AiProvider.local;
  List<ModelProfile> profiles=[];
  bool busy=true,loaded=false;
  String? error;
  String t(String en,String ru,String uz)=>widget.language=='ru'?ru:widget.language=='uz'?uz:en;
  @override void initState(){super.initState();load();}
  Future<void> load() async {
    try{final items=await ModelProfiles.load();if(mounted)setState((){profiles=items;loaded=true;error=null;});}
    catch(_){if(mounted)setState(()=>error=t('Cannot read profiles','Не удалось загрузить профили','Profillar yuklanmadi'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> change(List<ModelProfile> next) async {
    setState(()=>busy=true);
    try{await ModelProfiles.save(next);if(mounted)setState((){profiles=next;error=null;});}
    catch(_){if(mounted)setState(()=>error=t('Cannot save profiles','Не удалось сохранить профили','Profillar saqlanmadi'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  void add(){
    try{
      final item=ModelProfile(name.text.trim(),provider,model.text.trim(),provider==AiProvider.local?endpoint.text.trim():'');
      item.validate();
      if(profiles.any((p)=>p.name.toLowerCase()==item.name.toLowerCase()))throw const FormatException('Duplicate name');
      change([...profiles,item]);
    }catch(_){setState(()=>error=t('Check fields and choose a unique name','Проверьте поля и уникальность имени','Maydonlar va noyob nomni tekshiring'));}
  }
  @override void dispose(){name.dispose();model.dispose();endpoint.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:AlertDialog(
    title:Text(t('AI Model Center','Центр ИИ-моделей','AI modellar markazi')),
    content:SizedBox(width:480,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(t('Profiles are local. No credentials or prompts are stored here.','Профили локальные. Ключи и запросы здесь не сохраняются.','Profillar mahalliy. Kalitlar va so‘rovlar saqlanmaydi.')),
      if(busy)const LinearProgressIndicator(),
      for(final p in profiles)ListTile(title:Text(p.name),subtitle:Text('${p.provider.name} · ${p.model}'),onTap:busy?null:()=>Navigator.pop(context,p),trailing:IconButton(tooltip:t('Delete','Удалить','O‘chirish'),onPressed:busy?null:()=>change(profiles.where((x)=>!identical(x,p)).toList()),icon:const Icon(Icons.delete_outline))),
      const Divider(),
      TextField(controller:name,enabled:!busy&&loaded,maxLength:80,decoration:InputDecoration(labelText:t('Profile name','Название профиля','Profil nomi'))),
      DropdownButton<AiProvider>(value:provider,items:AiProvider.values.where((p)=>p!=AiProvider.offline).map((p)=>DropdownMenuItem(value:p,child:Text(p.name))).toList(),onChanged:busy||!loaded?null:(p){if(p!=null)setState(()=>provider=p);}),
      TextField(controller:model,enabled:!busy&&loaded,maxLength:150,decoration:const InputDecoration(labelText:'Model ID')),
      if(provider==AiProvider.local) ...[
        Wrap(spacing:6,children:[
          for(final e in {'Ollama':11434,'LM Studio':1234,'llama.cpp':8080}.entries)
            ActionChip(label:Text(e.key),onPressed:busy?null:()=>setState(()=>endpoint.text='http://127.0.0.1:${e.value}/v1/chat/completions')),
        ]),
        TextField(controller:endpoint,enabled:!busy&&loaded,decoration:const InputDecoration(labelText:'Loopback URL')),
      ],
      FilledButton(onPressed:busy||!loaded||profiles.length>=50?null:add,child:Text(t('Save profile','Сохранить профиль','Profilni saqlash'))),
      if(error!=null)Text(error!),
    ])))),
    actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:Text(t('Close','Закрыть','Yopish')))],
  ));
}

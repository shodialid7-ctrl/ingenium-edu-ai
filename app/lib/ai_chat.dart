import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_engine.dart';
import 'model_profiles.dart';
import 'key_vault.dart';
import 'voice_tools.dart';
import 'chat_history.dart';

class AiChat extends StatefulWidget {
  final String language;
  const AiChat({super.key, required this.language});
  @override State<AiChat> createState() => _AiChatState();
}
class _AiChatState extends State<AiChat> {
  final endpoint = TextEditingController(text:'http://127.0.0.1:11434/v1/chat/completions');
  final token = TextEditingController(), prompt = TextEditingController(), model = TextEditingController();
  final instructions = TextEditingController();
  final messages = <String>[];
  bool showOlder=false, clearing=false;
  int localMaxTokens=768;
  bool preferencesBusy=false;
  String? preferencesStatus;
  static const preferencesKey='ai_custom_instructions_v1';
  AiProvider provider = AiProvider.offline;
  bool busy = false, consent = false, ready = false, vaultBusy = false;
  String? vaultStatus;
  bool get cloud => provider != AiProvider.offline && provider != AiProvider.local;
  String? error;
  @override void initState(){super.initState();restore();}
  Future<void> restore() async {
    try {
      final p=await SharedPreferences.getInstance();
      final saved=p.getStringList('ai_history')??[];
      final savedInstructions=p.getString(preferencesKey)??'';
      if(mounted)setState((){
        messages.addAll(ChatHistory.bounded(saved));
        final savedLimit=p.getInt('local_chat_tokens')??768;
        localMaxTokens=[256,512,768,1024,2048].contains(savedLimit)?savedLimit:768;
        instructions.text=savedInstructions.length<=1500?savedInstructions:'';
      });
    } catch (_) {if(mounted)setState(()=>error='History could not be loaded');}
    finally {if(mounted)setState(()=>ready=true);}
  }
  Future<void> saveInstructions(bool remove) async {
    if(!ready||busy||preferencesBusy)return;
    final value=instructions.text.trim();
    if(value.length>1500)return;
    setState(()=>preferencesBusy=true);
    try{
      final p=await SharedPreferences.getInstance();
      final ok=remove?await p.remove(preferencesKey):await p.setString(preferencesKey,value);
      if(!ok)throw StateError('Preference save failed');
      if(mounted)setState((){
        if(remove){instructions.clear();consent=false;}
        preferencesStatus=remove?(widget.language=='ru'?'Инструкции удалены':widget.language=='uz'?'Ko‘rsatmalar o‘chirildi':'Instructions removed'):(widget.language=='ru'?'Инструкции сохранены':widget.language=='uz'?'Ko‘rsatmalar saqlandi':'Instructions saved');
      });
    }catch(_){if(mounted)setState(()=>preferencesStatus=widget.language=='ru'?'Ошибка сохранения':widget.language=='uz'?'Saqlash xatosi':'Save failed');}
    finally{if(mounted)setState(()=>preferencesBusy=false);}
  }
  Future<void> persist() async {
    final p=await SharedPreferences.getInstance();
    if(!await p.setStringList('ai_history',ChatHistory.bounded(messages)))throw StateError('History save failed');
  }
  Future<void> clearHistory() async {
    if(busy||clearing||!ready)return;
    setState(()=>clearing=true);
    try{
      final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:Text(tr('Clear local history?','Очистить локальную историю?','Mahalliy tarix tozalansinmi?')),
        content:Text(tr('This cannot be undone.','Это действие нельзя отменить.','Bu amalni bekor qilib bo‘lmaydi.')),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr('Cancel','Отмена','Bekor qilish'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(tr('Clear','Очистить','Tozalash')))]));
      if(confirmed!=true||!mounted)return;
      final p=await SharedPreferences.getInstance();
      if(!await p.remove('ai_history'))throw StateError('History removal failed');
      if(mounted)setState((){messages.clear();showOlder=false;error=null;});
    }catch(_){if(mounted)setState(()=>error=tr('History could not be cleared','Не удалось очистить историю','Tarix tozalanmadi'));}
    finally{if(mounted)setState(()=>clearing=false);}
  }
  Future<void> setTokenLimit(int value) async {
    setState((){localMaxTokens=value;consent=false;});
    try{final p=await SharedPreferences.getInstance();if(!await p.setInt('local_chat_tokens',value))throw StateError('Save failed');}
    catch(_){if(mounted)setState(()=>error=tr('Could not save token limit','Не удалось сохранить лимит','Limit saqlanmadi'));}
  }
  void selectProvider(AiProvider? value){
    if(value==null)return;
    setState((){provider=value;token.clear();model.clear();consent=false;error=null;vaultStatus=null;});
  }
  Future<void> manageKey(String action) async {
    if (!cloud || busy || vaultBusy) return;
    final selected = provider;
    setState((){vaultBusy=true;consent=false;vaultStatus=null;});
    try {
      if(action=='save') {
        await KeyVault.save(selected,token.text);
      } else if(action=='load') {
        final saved=await KeyVault.read(selected);
        if(mounted)token.text=saved??'';
        if(mounted)setState(()=>vaultStatus=saved==null?'No saved key':'Key loaded');
        return;
      } else if(action=='delete') {
        await KeyVault.remove(selected);
        if(mounted)token.clear();
      }
      if(mounted)setState(()=>vaultStatus=action=='save'?'Key saved securely':'Saved key removed');
    } catch (_) {
      if(mounted)setState(()=>vaultStatus='Secure storage operation failed');
    } finally {
      if(mounted)setState(()=>vaultBusy=false);
    }
  }
  @override void dispose(){endpoint.dispose();token.dispose();prompt.dispose();model.dispose();instructions.dispose();super.dispose();}
  Future<void> send() async {
    if(!ready||busy||clearing||vaultBusy||!consent||provider==AiProvider.offline)return;
    final message=prompt.text.trim();
    if(message.isEmpty||model.text.trim().isEmpty||(provider!=AiProvider.local&&token.text.trim().isEmpty)){
      setState(()=>error='Enter message, model and required key');return;
    }
    final preferences=instructions.text.trim();
    if(preferences.length>1500){setState(()=>error='Custom instructions exceed 1500 characters');return;}
    final requestMessage=preferences.isEmpty?message:'User response preferences:\n$preferences\n\nUser question:\n$message';
    final selected=provider, selectedModel=model.text.trim(), key=token.text, url=endpoint.text.trim();
    setState((){busy=true;error=null;consent=false;});
    try{
      final reply=await AiEngine.ask(provider:selected,model:selectedModel,message:requestMessage,
          language:widget.language,consent:true,apiKey:key,localUrl:url,localMaxTokens:localMaxTokens);
      if(!mounted)return;
      setState((){final next=ChatHistory.bounded([...messages,'You: $message','${selected.name}: $reply']);messages..clear()..addAll(next);showOlder=false;prompt.clear();});
      await persist();
    }catch(_){if(mounted)setState(()=>error='Request or history save failed. Check model, connection and credentials.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  String tr(String en,String ru,String uz)=>widget.language=='ru'?ru:widget.language=='uz'?uz:en;
  Widget messageBubble(BuildContext context,String message){
    final own=message.startsWith('You: ');
    final t=Theme.of(context);
    final separator=message.indexOf(': ');
    final content=separator>=0?message.substring(separator+2):message;
    return Align(alignment:own?Alignment.centerRight:Alignment.centerLeft,child:ConstrainedBox(
      constraints:const BoxConstraints(maxWidth:760),
      child:Card(elevation:0,color:own?t.colorScheme.primaryContainer:t.colorScheme.surfaceContainer,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        Text(own?tr('You','Вы','Siz'):separator>=0?message.substring(0,separator):'AI',style:t.textTheme.labelLarge?.copyWith(color:own?t.colorScheme.onPrimaryContainer:t.colorScheme.primary)),
        const SizedBox(height:6),
        SelectableText(content,style:TextStyle(color:own?t.colorScheme.onPrimaryContainer:t.colorScheme.onSurface)),
      ]))),
    ));
  }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(24),children:[
    Text(tr('AI assistant','ИИ-помощник','AI yordamchi'),style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w700)),
    const SizedBox(height:6),
    Text(tr('Learn, ask and explore at your own pace.','Учись, задавай вопросы и разбирай темы в своём темпе.','O‘z sur’atingizda o‘rganing va savol bering.')),
    const SizedBox(height:16),
    if(!ready)const LinearProgressIndicator(),
    Card(elevation:0,child:ExpansionTile(
      initiallyExpanded:provider==AiProvider.offline,
      leading:const Icon(Icons.tune),
      title:Text(tr('AI configuration','Настройки ИИ','AI sozlamalari')),
      subtitle:Text(provider.name),
      childrenPadding:const EdgeInsets.all(16),
      expandedCrossAxisAlignment:CrossAxisAlignment.stretch,
      children:[
    DropdownButton<AiProvider>(isExpanded:true,value:provider,items:AiProvider.values.map((p)=>DropdownMenuItem(value:p,child:Text(p.name))).toList(),onChanged:busy||vaultBusy?null:selectProvider),
    OutlinedButton.icon(onPressed:busy||vaultBusy?null:()async{
      final profile=await selectModelProfile(context,widget.language);
      if(!mounted||profile==null)return;
      selectProvider(profile.provider);
      setState((){model.text=profile.model;if(profile.provider==AiProvider.local)endpoint.text=profile.endpoint;consent=false;});
    },icon:const Icon(Icons.memory),label:Text(widget.language=='ru'?'Центр ИИ-моделей':widget.language=='uz'?'AI modellar markazi':'AI Model Center')),
    if(provider==AiProvider.offline)Text(tr('AI disabled. Study and exams remain available offline.','ИИ отключён. Учёба и экзамены доступны офлайн.','AI o‘chirilgan. Ta’lim va imtihonlar oflayn ishlaydi.')),
    if(provider!=AiProvider.offline)...[
      TextField(controller:model,enabled:!busy,onChanged:(_){if(consent)setState(()=>consent=false);},decoration:const InputDecoration(labelText:'Model ID')),
      if(provider==AiProvider.local)
        TextField(controller:endpoint,enabled:!busy,onChanged:(_){if(consent)setState(()=>consent=false);},decoration:const InputDecoration(labelText:'Loopback endpoint'))
      else
        TextField(controller:token,enabled:!busy&&!vaultBusy,onChanged:(_){if(consent)setState(()=>consent=false);},obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Your API key')),
      if(provider==AiProvider.local)...[
        const SizedBox(height:8),
        Text(tr('Local response token limit','Лимит токенов локального ответа','Mahalliy javob token limiti')),
        DropdownButton<int>(isExpanded:true,value:localMaxTokens,items:[for(final limit in [256,512,768,1024,2048])DropdownMenuItem(value:limit,child:Text('$limit tokens'))],onChanged:busy?null:(v){if(v!=null)setTokenLimit(v);}),
        Text(tr('Smaller limits reduce maximum response length. They do not guarantee low memory usage.','Меньший лимит сокращает ответ, но не гарантирует низкое потребление памяти.','Kichik limit javobni qisqartiradi, lekin kam xotirani kafolatlamaydi.')),
      ],
      if(cloud) Wrap(spacing:8,children:[
        OutlinedButton(onPressed:busy||vaultBusy?null:()=>manageKey('save'),child:const Text('Save key')),
        OutlinedButton(onPressed:busy||vaultBusy?null:()=>manageKey('load'),child:const Text('Load key')),
        TextButton(onPressed:busy||vaultBusy?null:()=>manageKey('delete'),child:const Text('Delete saved key')),
      ]),
      if(vaultStatus!=null) Text(vaultStatus!),
      TextField(controller:instructions,enabled:ready&&!busy&&!preferencesBusy,maxLength:1500,maxLines:3,onChanged:(_){if(consent)setState(()=>consent=false);},decoration:InputDecoration(
        labelText:widget.language=='ru'?'Мои инструкции для ИИ':widget.language=='uz'?'AI uchun ko‘rsatmalarim':'My AI instructions',
        helperText:widget.language=='ru'?'Передаются с запросом. Можно сохранить локально без шифрования.':widget.language=='uz'?'So‘rov bilan yuboriladi. Mahalliy shifrlanmagan saqlash ixtiyoriy.':'Sent with your message; optional unencrypted local storage.',
        hintText:widget.language=='ru'?'Например: объясняй как преподаватель, приводи примеры.':widget.language=='uz'?'Masalan: o‘qituvchi kabi tushuntir.':'For example: explain like a tutor, include examples.')),
      Wrap(spacing:8,children:[
        OutlinedButton(onPressed:ready&&!busy&&!preferencesBusy?()=>saveInstructions(false):null,child:Text(widget.language=='ru'?'Сохранить инструкции':widget.language=='uz'?'Ko‘rsatmalarni saqlash':'Save instructions')),
        TextButton(onPressed:ready&&!busy&&!preferencesBusy?()=>saveInstructions(true):null,child:Text(widget.language=='ru'?'Удалить инструкции':widget.language=='uz'?'Ko‘rsatmalarni o‘chirish':'Delete instructions')),
      ]),
      if(preferencesStatus!=null)Text(preferencesStatus!),
    ],
      ],
    )),
    const SizedBox(height:16),
    Row(children:[
      Expanded(child:Text(tr('Conversation','Переписка','Suhbat'),style:Theme.of(context).textTheme.titleLarge)),
      TextButton.icon(onPressed:busy||clearing||!ready||messages.isEmpty?null:clearHistory,icon:const Icon(Icons.delete_outline),label:Text(tr('Clear','Очистить','Tozalash'))),
    ]),
    Text(tr('History is stored locally without encryption. Avoid sensitive information.','История хранится локально без шифрования. Не вводите конфиденциальные данные.','Tarix mahalliy shifrlanmagan holda saqlanadi. Maxfiy ma’lumot kiritmang.'),style:Theme.of(context).textTheme.bodySmall),
    const SizedBox(height:8),
    if(messages.isEmpty)Card(elevation:0,child:Padding(padding:const EdgeInsets.all(24),child:Column(children:[
      const Icon(Icons.chat_bubble_outline,size:32),
      const SizedBox(height:8),
      Text(tr('No messages yet','Пока нет сообщений','Hozircha xabarlar yo‘q')),
      Text(tr('Choose a model and ask your first question.','Выберите модель и задайте первый вопрос.','Modelni tanlang va birinchi savolni bering.')),
    ]))),
    if(messages.length>20)TextButton.icon(onPressed:()=>setState(()=>showOlder=!showOlder),icon:Icon(showOlder?Icons.expand_less:Icons.expand_more),label:Text(showOlder?tr('Show recent only','Только последние','Faqat oxirgilar'):tr('Show older messages','Показать предыдущие сообщения','Oldingi xabarlarni ko‘rsatish'))),
    for(final message in (showOlder||messages.length<=20?messages:messages.sublist(messages.length-20)))messageBubble(context,message),
    if(busy)const LinearProgressIndicator(),
    if(messages.isNotEmpty)SpeakText(text:messages.last,language:widget.language),
    const SizedBox(height:12),
    if(provider!=AiProvider.offline)...[
      TextField(controller:prompt,enabled:!busy,maxLength:4000,maxLines:3,decoration:InputDecoration(hintText:tr('Ask a question…','Задайте вопрос…','Savol bering…')),onChanged:(_){if(consent)setState(()=>consent=false);}),
      OutlinedButton.icon(onPressed:busy||vaultBusy?null:()async{
        final text=await voiceInput(context,widget.language);
        if(mounted&&text!=null)setState((){prompt.text=text.length>4000?text.substring(0,4000):text;consent=false;});
      },icon:const Icon(Icons.mic),label:Text(widget.language=='ru'?'Голосовой ввод':widget.language=='uz'?'Ovozli kiritish':'Voice input')),
      CheckboxListTile(value:consent,onChanged:busy||vaultBusy?null:(v)=>setState(()=>consent=v??false),title:Text(provider==AiProvider.local?'Send this message and custom instructions to your local engine.':'Send this message and custom instructions to ${provider.name}. Provider fees and data processing may apply.')),
      FilledButton(onPressed:busy||clearing||vaultBusy||!consent||!ready?null:send,child:Text(busy?tr('Loading…','Загрузка…','Yuklanmoqda…'):tr('Send','Отправить','Yuborish'))),
    ],
    if(error!=null)Padding(padding:const EdgeInsets.all(12),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
  ]);
}

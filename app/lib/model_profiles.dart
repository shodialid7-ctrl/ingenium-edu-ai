import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_engine.dart';
import 'local_model_manager.dart';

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

enum ModelTask { study, summary, coding }

class DeviceMemory {
  static const tiers=[4,8,12,16,32,64];
  static int tierForBytes(int bytes) {
    if(bytes<=0)throw const FormatException('Invalid memory size');
    final gib=bytes/(1024*1024*1024);
    return tiers.where((tier)=>tier<=gib).fold<int>(4,(a,b)=>b);
  }
  static Future<int> detectWindowsBytes() async =>
    (await WindowsHardware.detect()).ramBytes;
}

class WindowsHardware {
  final int ramBytes;
  final String cpu;
  final List<String> gpus;
  final int? freeRamBytes;
  final List<String> nvidiaMemory;
  const WindowsHardware(this.ramBytes,this.cpu,this.gpus,{this.freeRamBytes,this.nvidiaMemory=const []});
  factory WindowsHardware.fromJson(Map<String,dynamic> data) {
    final ram=data['ram'];
    if(ram is! int||ram<=0)throw const FormatException('Invalid RAM');
    final cpu=data['cpu'];
    final gpu=data['gpus'];
    if(cpu is! String||gpu is! List)throw const FormatException('Invalid hardware response');
    final free=data['freeRam'];
    final nv=data['nvidiaMemory'];
    return WindowsHardware(ram,cpu.trim(),List.unmodifiable(gpu.whereType<String>().map((v)=>v.trim()).where((v)=>v.isNotEmpty)),
      freeRamBytes: free is int&&free>=0&&free<=ram?free:null,
      nvidiaMemory: nv is List?List<String>.unmodifiable(nv.whereType<String>().map((v)=>v.trim()).where((v)=>RegExp(r'^.{1,150},\s*[1-9][0-9]{0,6}$').hasMatch(v))):const []);
  }
  static Future<WindowsHardware> detect() async {
    if(!Platform.isWindows)throw UnsupportedError('Windows only');
    final root=Platform.environment['SystemRoot']??r'C:\Windows';
    final exe=File('$root\\System32\\WindowsPowerShell\\v1.0\\powershell.exe');
    final process=await Process.start(exe.path,[
      '-NoLogo','-NoProfile','-NonInteractive','-Command',
      r'$ErrorActionPreference="Stop"; [Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false); $ram=[long]((Get-CimInstance Win32_PhysicalMemory | Measure-Object -Property Capacity -Sum).Sum); $cpu=""; $gpus=@(); $free=$null; $nvMem=@(); try {$free=[long]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory)*1024} catch {}; try {$cpu=([string]((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)).Trim()} catch {}; try {$gpus=@(Get-CimInstance Win32_VideoController | ForEach-Object { [string]$_.Name })} catch {}; try {$paths=@((Join-Path $env:SystemRoot "System32\nvidia-smi.exe"),(Join-Path $env:ProgramFiles "NVIDIA Corporation\NVSMI\nvidia-smi.exe")); $nv=$paths | Where-Object {Test-Path -LiteralPath $_ -PathType Leaf} | Select-Object -First 1; if($nv){$nvMem=@(& $nv --query-gpu=name,memory.total --format=csv,noheader,nounits 2>$null | ForEach-Object {[string]$_}); if($LASTEXITCODE -ne 0){$nvMem=@()}}} catch {}; @{ram=$ram;cpu=$cpu;gpus=$gpus;freeRam=$free;nvidiaMemory=$nvMem} | ConvertTo-Json -Compress'
    ],runInShell:false);
    try{
      final results=await Future.wait<Object>([
        process.exitCode,
        process.stdout.transform(utf8.decoder).join(),
        process.stderr.drain<void>().then<Object>((_)=>''),
      ]).timeout(const Duration(seconds:12));
      if(results[0]!=0)throw const FormatException('Hardware detection failed');
      return WindowsHardware.fromJson(Map<String,dynamic>.from(jsonDecode((results[1] as String).trim()) as Map));
    }finally{process.kill();}
  }
}

class LocalModelRecommendation {
  final String model;
  final int ramGb;
  final ModelTask task;
  const LocalModelRecommendation(this.model,this.ramGb,this.task);
  static const catalog=[
    LocalModelRecommendation('qwen3:1.7b',8,ModelTask.study),
    LocalModelRecommendation('gemma3:1b',8,ModelTask.summary),
    LocalModelRecommendation('qwen2.5-coder:1.5b',8,ModelTask.coding),
    LocalModelRecommendation('qwen3:4b',12,ModelTask.study),
    LocalModelRecommendation('gemma3:4b',12,ModelTask.summary),
    LocalModelRecommendation('qwen2.5-coder:3b',12,ModelTask.coding),
    LocalModelRecommendation('qwen3:8b',16,ModelTask.study),
    LocalModelRecommendation('qwen3:8b',16,ModelTask.summary),
    LocalModelRecommendation('qwen2.5-coder:7b',16,ModelTask.coding),
    LocalModelRecommendation('qwen3:14b',32,ModelTask.study),
    LocalModelRecommendation('gemma3:12b',32,ModelTask.summary),
    LocalModelRecommendation('qwen2.5-coder:14b',32,ModelTask.coding),
    LocalModelRecommendation('qwen3:32b',64,ModelTask.study),
    LocalModelRecommendation('qwen3:32b',64,ModelTask.summary),
    LocalModelRecommendation('qwen2.5-coder:32b',64,ModelTask.coding),
  ];
  static List<LocalModelRecommendation> forDevice(int ram,ModelTask task)=>
    catalog.where((m)=>m.ramGb<=ram&&m.task==task).toList().reversed.toList();
  // Conservative advisory budget for quantized models, including a 1 GiB OS headroom.
  static int freeBudgetGiB(int tier)=>switch(tier){8=>3,12=>5,16=>8,32=>14,64=>26,_=>3};
  static bool hasFreeMemory(int tier,int? freeBytes)=>freeBytes==null||freeBytes>=freeBudgetGiB(tier)*1024*1024*1024;
  ModelProfile toProfile()=>ModelProfile(model,AiProvider.local,model,'http://127.0.0.1:11434/v1/chat/completions');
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
  int ramGb=4;
  bool detecting=false;
  String? memoryStatus;
  WindowsHardware? hardware;
  List<String>? installedModels;
  LocalModelManager? localManager;
  PullProgress? downloadProgress;
  String? localStatus;
  bool downloading=false, checkingLocal=false;
  Future<void> refreshModels() async {
    if(downloading||checkingLocal)return;
    final manager=LocalModelManager();
    localManager=manager;
    setState(()=>checkingLocal=true);
    try {
      final models=await manager.installed();
      if(mounted)setState((){installedModels=models;localStatus=t('Ollama connected','Ollama подключена','Ollama ulandi');});
    } catch(_) {
      if(mounted)setState((){installedModels=null;localStatus=t('Start Ollama and retry.','Запустите Ollama и повторите проверку.','Ollama ni ishga tushiring va qayta tekshiring.');});
    } finally {
      manager.close();
      if(identical(localManager,manager))localManager=null;
      if(mounted)setState(()=>checkingLocal=false);
    }
  }
  Future<void> downloadModel(LocalModelRecommendation item) async {
    if(downloading||checkingLocal||busy)return;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(t('Download model?','Загрузить модель?','Model yuklansinmi?')),
      content:Text('${item.model}\n'+t('Ollama will use the internet and may download several GB. Free disk space is required.','Ollama воспользуется интернетом. Загрузка может занять несколько ГБ диска.','Ollama internetdan foydalanadi. Bir necha GB bo‘sh joy talab qilinishi mumkin.')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('Cancel','Отмена','Bekor qilish'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('Download','Загрузить','Yuklash')))]));
    if(ok!=true||!mounted||downloading||checkingLocal)return;
    final manager=LocalModelManager();
    localManager=manager;
    setState((){downloading=true;downloadProgress=null;localStatus=null;});
    try{
      await for(final progress in manager.pull(item.model,consent:true)){
        if(mounted)setState(()=>downloadProgress=progress);
      }
      if(mounted)setState(()=>localStatus=t('Download complete','Загрузка завершена','Yuklash tugadi'));
    }catch(_){
      if(mounted)setState(()=>localStatus=t('Download interrupted. Check Ollama and disk space.','Загрузка прервана. Проверьте Ollama и свободное место.','Yuklash uzildi. Ollama va bo‘sh joyni tekshiring.'));
    }finally{
      manager.close();
      if(identical(localManager,manager))localManager=null;
      if(mounted)setState(()=>downloading=false);
    }
    if(mounted){final result=localStatus;await refreshModels();if(mounted&&result!=null)setState(()=>localStatus=result);}
  }
  Future<void> detectMemory() async {
    if(detecting)return;
    setState(()=>detecting=true);
    try{
      final detected=await WindowsHardware.detect();
      final bytes=detected.ramBytes;
      if(mounted)setState((){
        hardware=detected;
        ramGb=DeviceMemory.tierForBytes(bytes);
        final installed=(bytes/(1024*1024*1024)).toStringAsFixed(1);
        memoryStatus=t('Installed RAM: $installed GiB','Установлено RAM: $installed ГиБ','RAM: $installed GiB');
      });
     }catch(_){if(mounted)setState((){hardware=null;memoryStatus=t('Detection unavailable. Select RAM manually.','Не удалось определить RAM. Выберите вручную.','RAM aniqlanmadi. Qo‘lda tanlang.');});}
    finally{if(mounted)setState(()=>detecting=false);}
  }
  ModelTask task=ModelTask.study;
  String taskLabel(ModelTask value){
    switch(value){
      case ModelTask.study:return t('Study / general','Учёба / общие задачи','Ta’lim / umumiy vazifalar');
      case ModelTask.summary:return t('Text summaries','Конспекты / тексты','Matn / konspekt');
      case ModelTask.coding:return t('Programming','Программирование','Dasturlash');
    }
  }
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
  @override void dispose(){localManager?.close();name.dispose();model.dispose();endpoint.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy&&!downloading&&!checkingLocal,child:AlertDialog(
    title:Text(t('AI Model Center','Центр ИИ-моделей','AI modellar markazi')),
    content:SizedBox(width:480,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(t('Profiles are local. No credentials or prompts are stored here.','Профили локальные. Ключи и запросы здесь не сохраняются.','Profillar mahalliy. Kalitlar va so‘rovlar saqlanmaydi.')),
      if(busy)const LinearProgressIndicator(),
      const SizedBox(height:12),
      Text(t('Recommended local models','Рекомендуемые локальные модели','Tavsiya etilgan mahalliy modellar'),style:Theme.of(context).textTheme.titleMedium),
      Text(t('Select installed system RAM and a task. Estimates, not performance benchmarks. Downloads require confirmation.','Выберите объём RAM устройства и задачу. Это ориентиры, а не тест производительности. Загрузка только с подтверждением.','RAM hajmi va vazifani tanlang. Bu taxminiy tavsiya, qurilma sinovi emas. Yuklash tasdiqlashni talab qiladi.')),
      if(Platform.isWindows)OutlinedButton.icon(onPressed:busy||detecting?null:detectMemory,icon:const Icon(Icons.memory),label:Text(detecting?t('Detecting…','Определение…','Aniqlanmoqda…'):t('Detect hardware','Определить оборудование','Qurilmani aniqlash'))),
      if(memoryStatus!=null)Text(memoryStatus!),
      if(hardware!=null)...[
        if(hardware!.cpu.isNotEmpty)Text('CPU: ${hardware!.cpu}'),
        if(hardware!.gpus.isNotEmpty)Text('GPU: ${hardware!.gpus.join(" / ")}'),
        if(hardware!.freeRamBytes!=null)Text(t('Available RAM snapshot: ${(hardware!.freeRamBytes!/1073741824).toStringAsFixed(1)} GiB','Свободная RAM при проверке: ${(hardware!.freeRamBytes!/1073741824).toStringAsFixed(1)} ГиБ','Bo‘sh RAM: ${(hardware!.freeRamBytes!/1073741824).toStringAsFixed(1)} GiB')),
        for(final entry in hardware!.nvidiaMemory)Text('VRAM (NVIDIA): $entry MiB'),
        Text(t('VRAM is shown only if reported by NVIDIA tools. Recommendations use system RAM; refresh before starting AI.','VRAM показывается только по данным NVIDIA. Подбор основан на RAM; обновите проверку перед запуском ИИ.','VRAM faqat NVIDIA ma’lumotiga ko‘ra. Tavsiyalar RAM asosida; AI boshlashdan oldin tekshiring.')),
      ],
      DropdownButton<int>(isExpanded:true,value:ramGb,items:[for(final size in DeviceMemory.tiers)DropdownMenuItem(value:size,child:Text('$size GB RAM'))],onChanged:busy||detecting?null:(v){if(v!=null)setState(()=>ramGb=v);}),
      DropdownButton<ModelTask>(isExpanded:true,value:task,items:[for(final item in ModelTask.values)DropdownMenuItem(value:item,child:Text(taskLabel(item)))],onChanged:busy?null:(v){if(v!=null)setState(()=>task=v);}),
      if(ramGb<8)Text(t('Use offline study or optional cloud AI. Local AI is not recommended.','Используйте автономную учёбу или облачный ИИ. Локальный ИИ не рекомендуется.','Oflayn ta’lim yoki bulut AI dan foydalaning. Mahalliy AI tavsiya etilmaydi.')),
      if(Platform.isWindows)...[
        OutlinedButton.icon(onPressed:busy||downloading||checkingLocal?null:refreshModels,icon:const Icon(Icons.sync),label:Text(t('Check installed models','Проверить установленные модели','O‘rnatilgan modellarni tekshirish'))),
        if(checkingLocal)const LinearProgressIndicator(),
        if(localStatus!=null)Text(localStatus!),
        if(installedModels!=null)...[
          Text(t('Installed in Ollama','Установлено в Ollama','Ollama da o‘rnatilgan')),
          for(final id in installedModels!)ListTile(title:Text(id),leading:const Icon(Icons.check_circle_outline),onTap:busy||downloading||checkingLocal?null:()=>Navigator.pop(context,ModelProfile(id,AiProvider.local,id,'http://127.0.0.1:11434/v1/chat/completions'))),
        ],
        if(downloading)...[
          Text(downloadProgress?.status??t('Starting…','Подготовка…','Boshlanmoqda…')),
          LinearProgressIndicator(value:downloadProgress?.fraction),
          Text(t('Progress is for the current layer.','Прогресс текущего слоя модели.','Joriy qatlam yuklanishi.')),
          OutlinedButton(onPressed:()=>localManager?.close(),child:Text(t('Disconnect download','Прервать соединение','Ulanishni uzish'))),
        ],
      ],
      for(final item in LocalModelRecommendation.forDevice(ramGb,task))
        ListTile(
          contentPadding:EdgeInsets.zero,
          title:Text(item.model),
          subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            SelectableText('ollama pull ${item.model}'),
            if(!LocalModelRecommendation.hasFreeMemory(item.ramGb,hardware?.freeRamBytes))
              Text(t('Low free RAM: close other apps or choose a smaller model.','Мало свободной RAM: закройте другие приложения или выберите меньшую модель.','Bo‘sh RAM kam: boshqa ilovalarni yoping yoki kichik modelni tanlang.'),style:TextStyle(color:Theme.of(context).colorScheme.error)),
          ]),
          trailing:Platform.isWindows&&!(installedModels?.contains(item.model)??false)?IconButton(tooltip:t('Download model','Загрузить модель','Modelni yuklash'),onPressed:busy||downloading||checkingLocal?null:()=>downloadModel(item),icon:const Icon(Icons.download)):Text('${item.ramGb}+ GB'),
          onTap:busy||downloading||checkingLocal?null:()=>Navigator.pop(context,item.toProfile()),
        ),
      Text(t('Install and start Ollama separately, then use the download button on Windows or run the pull command. For LM Studio or llama.cpp, create a custom profile with the exact model ID. Use small context sizes on limited RAM.','Установите и запустите Ollama отдельно, затем нажмите загрузку в Windows или выполните команду pull. Для LM Studio или llama.cpp создайте свой профиль с точным ID модели. При малом объёме RAM выбирайте короткий контекст.','Ollama ni alohida o‘rnating va ishga tushiring, so‘ng Windows da yuklash tugmasini yoki pull buyrug‘ini ishlating. LM Studio yoki llama.cpp uchun aniq model ID bilan profil yarating. RAM kam bo‘lsa qisqa kontekstdan foydalaning.')),
      const Divider(),
      Text(t('Your saved profiles','Ваши сохранённые профили','Saqlangan profillaringiz'),style:Theme.of(context).textTheme.titleMedium),
      for(final p in profiles)ListTile(title:Text(p.name),subtitle:Text('${p.provider.name} · ${p.model}'),onTap:busy||downloading||checkingLocal?null:()=>Navigator.pop(context,p),trailing:IconButton(tooltip:t('Delete','Удалить','O‘chirish'),onPressed:busy?null:()=>change(profiles.where((x)=>!identical(x,p)).toList()),icon:const Icon(Icons.delete_outline))),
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
    ]))),
    actions:[TextButton(onPressed:busy||downloading||checkingLocal?null:()=>Navigator.pop(context),child:Text(t('Close','Закрыть','Yopish')))],
  ));
}

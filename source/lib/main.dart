import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'design.dart';
import 'session.dart';
import 'editor.dart';

void main() => runApp(const StillApp());

class StillApp extends StatelessWidget {
  const StillApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Still', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3:true, scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor:blue).copyWith(primary:ink, onSurface:ink),
      textTheme: ThemeData.light().textTheme.apply(bodyColor:ink,displayColor:ink)),
    home: const Dashboard(),
  );
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> with WidgetsBindingObserver {
  static const channel = MethodChannel('still/log');
  List<Session> sessions = [];
  Session? live;
  Kind kind = Kind.study;
  String title = '';
  int tab = 0;
  bool busy = false, loaded = false, refreshPending = false;
  DateTime now = DateTime.now();
  Timer? tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await sync();
    });
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      sync();
    } else {
      tick?.cancel();
    }
  }

  @override
  void dispose() {
    tick?.cancel();
    channel.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void scheduleTick() {
    tick?.cancel();
    tick = Timer.periodic(Duration(seconds: live == null ? 30 : 1), (_) {
      final next = DateTime.now();
      if (midnight(now) != midnight(next) || (live != null && tab == 0)) {
        setState(() => now = next);
      }
    });
  }

  Future<void> sync([String action = 'read', Map<String,dynamic>? data]) async {
    if (busy) {
      if (action == 'read') refreshPending = true;
      return;
    }
    setState(() => busy = true);
    try {
      final rows = await channel.invokeListMethod<dynamic>(action,data);
      if (!mounted) return;
      final updated = rows!.map((r)=>Session.decode(r as Map)).toList();
      final active = updated.where((s)=>s.end == null).firstOrNull;
      setState(() {
        now = DateTime.now();
        loaded = true;
        sessions = updated;
        if (live != null && active == null) title = '';
        live = active;
        if (active != null) kind = active.kind;
      });
      scheduleTick();
      if (action != 'read') HapticFeedback.selectionClick();
    } catch (e) {
      if (!mounted) return;
      final message = e is PlatformException ? e.message : null;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message ?? 'Could not load your sessions. Try again on Android.'),
        action: SnackBarAction(label:'Refresh',onPressed:()=>sync())));
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (refreshPending) {
          refreshPending = false;
          sync();
        }
      }
    }
  }

  Future<void> edit([Session? session]) async {
    final data = await showModalBottomSheet<Map<String,dynamic>>(
      context:context, isScrollControlled:true, useSafeArea:true,
      builder:(_)=>Editor(session,kind,sessions));
    if (!mounted || data == null) return;
    await sync(data.remove('delete') == true ? 'delete' : 'save',data);
  }

  Future<void> label() async {
    var draft = title;
    final result = await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title: const Text('Session name'),
      content: TextFormField(initialValue:title,autofocus:true,maxLength:60,
        onChanged:(v)=>draft=v,onFieldSubmitted:(v)=>Navigator.pop(ctx,v),
        decoration: InputDecoration(hintText:kind == Kind.study ? 'SQL joins' : 'Portfolio updates')),
      actions: [
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,draft),child:const Text('Done')),
      ]));
    if (mounted && result != null) setState(()=>title=result.trim());
  }

  Widget hero() {
    final active = live;
    final motion = !MediaQuery.disableAnimationsOf(context);
    return ClipRRect(borderRadius:BorderRadius.circular(32),child: Stack(
      alignment: Alignment.center, children:[
        Positioned.fill(child: RepaintBoundary(child: AnimatedSwitcher(
          duration: motion ? const Duration(milliseconds:360) : Duration.zero,
          child: CustomPaint(key:ValueKey(kind),painter:Horizon(kind == Kind.work),size:Size.infinite)))),
        Padding(padding:const EdgeInsets.fromLTRB(20,20,20,24),child:Column(children:[
          if (active == null)
            ConstrainedBox(constraints:const BoxConstraints(maxWidth:245),
              child:Switcher(const ['Study','Work'],kind.index,(i)=>setState(()=>kind=Kind.values[i])))
          else
            Glass(child:Padding(padding:const EdgeInsets.symmetric(horizontal:24,vertical:15),
              child:Text('${active.kind.label} in progress',style:const TextStyle(fontWeight:FontWeight.w600)))),
          const SizedBox(height:22),
          FittedBox(fit:BoxFit.scaleDown,child:Text(clock(active?.elapsed(now) ?? Duration.zero),
            style:const TextStyle(fontSize:64,letterSpacing:-2.5,height:1.08,fontWeight:FontWeight.w500,
              fontFeatures:[FontFeature.tabularFigures()]))),
          if (active == null) TextButton.icon(onPressed:label,icon:const Icon(Icons.edit_outlined,size:16),
            label:Text(title.isEmpty ? 'Name this session' : title,maxLines:1,overflow:TextOverflow.ellipsis))
          else SizedBox(height:48,child:Center(child:Text(active.name, maxLines:1, overflow:TextOverflow.ellipsis))),
          const SizedBox(height:52),
          FilledButton.icon(
            style:FilledButton.styleFrom(backgroundColor:Colors.white,foregroundColor:ink,
              minimumSize:const Size(190,54),textStyle:const TextStyle(fontSize:16,fontWeight:FontWeight.w600)),
            onPressed:busy || !loaded ? null : () => active == null ?
              sync('start',{'kind':kind.name,'title':title}) : sync('stop',{'id':active.id}),
            icon:Icon(active == null ? Icons.play_arrow_rounded : Icons.stop_rounded),
            label:Text(active == null ? 'Start ${kind.label.toLowerCase()}' : 'Stop and save')),
        ])),
      ]));
  }

  Widget metric(Kind type, Duration duration) => Expanded(child:Container(
    padding:const EdgeInsets.all(18), decoration:panel,
    child:Column(crossAxisAlignment: CrossAxisAlignment.start,children:[
      Row(children:[
        Icon(type == Kind.study ? Icons.menu_book_rounded : Icons.work_outline_rounded,
          size:19,color:type == Kind.study ? blue : coral),
        const SizedBox(width:8),Flexible(child:Text(type.label,style:const TextStyle(color:muted))),
      ]),
      const SizedBox(height:8),
      FittedBox(child:Text(brief(duration),style:const TextStyle(fontSize:26,fontWeight:FontWeight.w600))),
    ])));

  Widget today() {
    final recent = sessions.where((s)=>s.end == null || s.end!.isAfter(midnight(now,-6))).toList();
    final week = List.generate(7,(i)=>Day(midnight(now,i-6),recent,now));
    return ListView(key:const ValueKey('today'),padding:const EdgeInsets.fromLTRB(18,0,18,108),
      physics:const BouncingScrollPhysics(parent:AlwaysScrollableScrollPhysics()),children:[
        hero(),const SizedBox(height:14),
        Row(children:[metric(Kind.study,week.last.study),const SizedBox(width:12),metric(Kind.work,week.last.work)]),
        const SizedBox(height:14), Week(week),
      ]);
  }

  Widget history() {
    if (sessions.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min,children:[
        const Icon(Icons.history_rounded,size:42,color:muted),
        const SizedBox(height:12),const Text('No sessions yet'),
        TextButton(onPressed:()=>edit(),child:const Text('Log a past session')),
      ]));
    }
    return ListView.separated(key:const ValueKey('history'),padding:const EdgeInsets.fromLTRB(18,0,18,108),
      itemCount:sessions.length,separatorBuilder:(_,i)=>const SizedBox(height:10),
      itemBuilder:(_,i) {
        final s=sessions[i];
        return Material(color:Colors.white,borderRadius:BorderRadius.circular(22),clipBehavior:Clip.antiAlias,
          child:ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:6),
            onTap:() {
              if (s.end == null) {
                setState(()=>tab=0);
              } else {
                edit(s);
              }
            },
            leading:Icon(s.kind == Kind.study ? Icons.menu_book_rounded : Icons.work_outline_rounded,
              color:s.kind == Kind.study ? blue : coral),
            title:Text(s.name,maxLines:2,overflow:TextOverflow.ellipsis),
            subtitle:Text('${dateLabel(s.start)} ${s.start.year} · ${timeLabel(s.start)}'),
            trailing:Text(s.end == null ? 'Live' : brief(s.elapsed(now)),
              style:const TextStyle(fontWeight:FontWeight.w600))));
      });
  }

  @override
  Widget build(BuildContext context) => Scaffold(body:SafeArea(child:Center(
    child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:580),child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(24,20,18,18),child:Row(children:[
        Expanded(child:Column(crossAxisAlignment: CrossAxisAlignment.start,children:[
          Text(dateLabel(now),style:const TextStyle(color:muted,fontSize:14,fontWeight:FontWeight.w500)),
          Text(tab == 0 ? 'Today' : 'History',style:const TextStyle(fontSize:35,fontWeight:FontWeight.bold,letterSpacing:-1.2)),
        ])),
        IconButton.filled(tooltip:'Log a past session',onPressed:!loaded || busy ? null : ()=>edit(),
          icon:const Icon(Icons.add_rounded),style:IconButton.styleFrom(minimumSize:const Size.square(48))),
      ])),
      Expanded(child:Stack(alignment:Alignment.bottomCenter,children:[
        Positioned.fill(child:AnimatedSwitcher(
          duration:MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:230),
          child:tab == 0 ? today() : history())),
        Positioned(bottom:14,left:36,right:36,child:Center(child:ConstrainedBox(
          constraints:const BoxConstraints(maxWidth:300),child:DecoratedBox(
            decoration:BoxDecoration(borderRadius:BorderRadius.circular(44),boxShadow:const [
              BoxShadow(color:Color(0x200e3061),blurRadius:22,offset:Offset(0,7))]),
            child:Switcher(const ['Today','History'],tab,(i)=>setState(() {now=DateTime.now();tab=i;})))))),
      ])),
    ])),
  )));
}

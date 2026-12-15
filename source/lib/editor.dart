import 'package:flutter/material.dart';
import 'design.dart';
import 'session.dart';

class Editor extends StatefulWidget {
  const Editor(this.session, this.initial, this.sessions, {super.key});
  final Session? session;
  final Kind initial;
  final List<Session> sessions;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late Kind kind;
  late DateTime start, end;
  late String title;
  @override
  void initState() {
    super.initState();
    final old = widget.session;
    kind = old?.kind ?? widget.initial;
    title = old?.title ?? '';
    end = old?.end ?? DateTime.now();
    start = old?.start ?? end.subtract(const Duration(minutes:30));
  }

  Future<void> pick(bool first) async {
    final original = first ? start : end;
    final now = DateTime.now();
    final day = await showDatePicker(context:context,initialDate:original.isAfter(now) ? now : original,
      firstDate:DateTime(1970),lastDate:now);
    if (!mounted || day == null) return;
    final time = await showTimePicker(context:context,initialTime:TimeOfDay.fromDateTime(original));
    if (!mounted || time == null) return;
    final selection = DateTime(day.year,day.month,day.day,time.hour,time.minute);
    setState(() {
      if (first) {
        start = selection;
      } else {
        end = selection;
      }
    });
  }

  Future<void> remove() async {
    final confirmed = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Delete this session?'),content:const Text('This removes its time from your totals.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete')),
      ]));
    if (mounted && confirmed == true) {
      Navigator.pop(context,<String,dynamic>{'id':widget.session!.id,'delete':true});
    }
  }

  @override
  Widget build(BuildContext context) {
    final overlaps = widget.sessions.any((s) => s.id != widget.session?.id &&
      s.start.isBefore(end) && (s.end == null || s.end!.isAfter(start)));
    final valid = !overlaps && start.isBefore(end) && !end.isAfter(DateTime.now());
    return SingleChildScrollView(padding:EdgeInsets.fromLTRB(22,22,22,
      24+MediaQuery.viewInsetsOf(context).bottom+MediaQuery.paddingOf(context).bottom),
      child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.stretch,children:[
        Row(children:[
          Expanded(child:Text(widget.session == null ? 'Log a session' : 'Edit session',
            style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold))),
          if (widget.session != null) IconButton(tooltip:'Delete',onPressed:remove,icon:const Icon(Icons.delete_outline_rounded)),
          IconButton(tooltip:'Close',onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close_rounded)),
        ]),
        const SizedBox(height:18),
        Switcher(const ['Study','Work'],kind.index,(i)=>setState(()=>kind=Kind.values[i])),
        TextFormField(initialValue:title,maxLength:60,onChanged:(v)=>title=v,
          decoration:const InputDecoration(labelText:'Session name (optional)')),
        for(final first in [true,false])
          ListTile(contentPadding:EdgeInsets.zero,title:Text(first ? 'Start' : 'End'),
            subtitle:Text('${dateLabel(first ? start : end)} ${(first ? start : end).year}  ·  ${timeLabel(first ? start : end)}'),
            trailing:const Icon(Icons.schedule_rounded),onTap:()=>pick(first)),
        if (!valid) Text(overlaps ? 'That time overlaps another session.' : 'Choose a start before the end, both in the past.',style:TextStyle(color:Colors.red)),
        const SizedBox(height:16),
        FilledButton(onPressed:!valid ? null : ()=>Navigator.pop(context,<String,dynamic>{
          if(widget.session != null) 'id':widget.session!.id,
          'kind':kind.name,'title':title.trim(),'start':start.millisecondsSinceEpoch,'end':end.millisecondsSinceEpoch,
        }),child:Text(valid ? 'Save  ·  ${brief(end.difference(start))}' : 'Save')),
      ]));
  }
}

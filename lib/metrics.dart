String capacity(num n) {
  var amount = n.toDouble();
  const units = ['B','KiB','MiB','GiB','TiB','PiB'];
  var i = 0;
  while (amount >= 1024 && i < units.length-1) {
    amount /= 1024;
    i++;
  }
  return '${amount.toStringAsFixed(i == 0 ? 0 : 2)} ${units[i]}';
}

typedef Reading = ({String text,double? fraction});
Reading? reading(String name, Map r) {
  Reading line(String text,[double? ratio]) => (text:text,fraction:ratio);
  Reading? usage(dynamic used,dynamic total) {
    if (used is! num || total is! num || total<=0 || used<0 || used>total) return null;
    final f = used/total;
    return line('${(100*f).toStringAsFixed(1)}% · ${capacity(used)} / ${capacity(total)}',f);
  }
  final cpu=r['cpu'], mem=r['mem'], size=r['fssizeStor'], free=r['frsizeStor'];
  if (name=='CPU' && cpu is Map) {
    final busy=cpu['busy'];
    final load=busy is Map ? busy['all'] : busy;
    if (load is num && load>=0 && load<=100) {
      return line('$load%'+(cpu['temp'] is num ? ' · ${cpu['temp']} °C' : ''),load/100);
    }
  }
  if (name=='内存' && mem is Map) return usage(mem['used'],mem['total']);
  if (name=='空间容量' && size is num && free is num) return usage(size-free,size);
  final items=r[const {'网络':'ifs','GPU':'gpu','磁盘读写':'disk','物理磁盘':'disk','存储信息':'array'}[name]];
  if (items is! List) return null;
  final lines=<String>[];
  for (final item in items.whereType<Map>()) {
    final id=item['name']??'—';
    if (name=='网络') lines.add('$id   ↓ ${item['receive']??'—'}   ↑ ${item['transmit']??'—'}');
    if (name=='GPU') lines.add('${item['device']??id}');
    if (name=='磁盘读写') lines.add('$id  ${item['temp']??'—'} °C · 读 ${item['read']??'—'}  写 ${item['write']??'—'}');
    if (name=='物理磁盘' && item['size'] is num) lines.add('$id · ${item['type']??'磁盘'} · ${capacity(item['size'])}');
    if (name=='存储信息' && item['frsize'] is num) lines.add('${item['mountpoint']??id} · 剩余 ${capacity(item['frsize'])}');
  }
  return lines.isEmpty ? null : line(lines.join('\n'));
}

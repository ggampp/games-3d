import type { Network } from '../rail/network';
import type { RouteSpan } from './sim';
import type { Train } from './train';

// Blocos em coordenadas da via, independentes do sentido do trem.
// Os acessos de uma agulha compartilham também uma zona de proteção.
function* blocks(net: Network, spans: RouteSpan[], horizon = Infinity) {
  let offset = 0;
  for (const { seg, from, to, dir } of spans) {
    const { length, a, b } = net.segments.get(seg)!;
    const count = Math.max(1, Math.ceil(length / 12));
    const size = length / count;
    const index = (s: number) => Math.min(count - 1, Math.max(0, Math.floor(s / size)));
    if (!Number.isFinite(from) || !Number.isFinite(to) || !Number.isFinite(size) || size <= 0) {
      throw new Error('Trecho sem comprimento válido.');
    }
    const first = index(dir > 0 ? from : to);
    const last = index(dir > 0 ? to : from);
    for (let i = first; i >= 0 && i < count; i += dir) {
      const d = offset + Math.max(0, dir > 0 ? i * size - from : to - (i + 1) * size);
      if (d > horizon) return;
      yield { key: seg + '/' + i, d };
      if (i === 0) yield { key: '@' + a, d };
      if (i === count - 1) yield { key: '@' + b, d };
      if (i === last) break;
    }
    offset += to - from;
  }
}

function occupied(net: Network, tr: Train): RouteSpan[] {
  return tr.path.map(({ seg, dir }, i) => {
    const L = net.segments.get(seg)!.length;
    const tail = i === 0 ? tr.tailS : 0;
    const head = i === tr.path.length - 1 ? tr.headS : L;
    return { seg, dir, from: dir > 0 ? tail : L - head, to: dir > 0 ? head : L - tail };
  });
}

export class BlockTable {
  private owners = new Map<string, Train>();

  // A ocupação física sempre precede os pedidos de reserva.
  reset(net: Network, trains: Train[]): boolean {
    this.owners.clear();
    for (const tr of trains) {
      for (const { key } of blocks(net, occupied(net, tr))) {
        const owner = this.owners.get(key);
        if (owner && owner !== tr) return false;
        this.owners.set(key, tr);
      }
    }
    return true;
  }

  reserve(net: Network, tr: Train, spans: RouteSpan[], horizon: number) {
    for (const { key, d } of blocks(net, spans, horizon)) {
      const owner = this.owners.get(key);
      if (owner && owner !== tr) return { owner, distance: d };
      this.owners.set(key, tr);
    }
    return null;
  }
}

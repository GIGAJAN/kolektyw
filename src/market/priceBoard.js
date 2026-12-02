// The price board at the scrapyard: every common metal with today's price,
// the change since yesterday (▲ / ▼) and a small chart of the last days,
// so you can guess whether to sell now or wait.
import { METALS } from '../data/metals.js';
import { state } from '../state.js';
import { priceOf, yesterdayOf, historyOf, isPrecious } from './prices.js';
import { eventsAffecting } from './events.js';
import { stillNeeded } from '../elevator.js';
import { formatNeed } from './elevatorNeeds.js';


// Two tables: common metals per kg, precious metals per gram (#36).
export function renderPriceBoard(container) {
  const needed = stillNeeded(); // what the next elevator stage still wants (sell or build)
  const ids = Object.keys(METALS);
  container.innerHTML = boardTable(ids.filter((id) => !isPrecious(id)), needed, false) +
    boardTable(ids.filter(isPrecious), needed, true);
}

function boardTable(ids, needed, perGram) {
  const unit = perGram ? 1000 : 1;
  const rows = ids.map((id) => {
    const today = priceOf(id);
    const before = yesterdayOf(id);
    const change = before ? ((today - before) / before) * 100 : 0;
    const arrow = Math.abs(change) < 0.5 ? '·' : change > 0 ? '▲' : '▼';
    const colour = Math.abs(change) < 0.5 ? '#a89f8a' : change > 0 ? '#9fdc7a' : '#ff8a6a';
    const owned = state.metals[id] ? ' style="color:#f0d68a"' : '';
    // A radio icon marks metals that a running news event is pushing (hover for the headline).
    const news = eventsAffecting(id);
    const tip = news.map((n) => `${n.headline} (${n.pct > 0 ? '+' : ''}${n.pct}%, jeszcze ${n.left} dn.)`).join(' | ').replace(/"/g, '&quot;');
    const mark = news.length ? ` <span title="${tip}" style="color:#e0b25a;font-size:11px;cursor:help">📻 ${news.reduce((s, n) => s + n.pct, 0) > 0 ? '↑' : '↓'}</span>` : '';
    return `<tr>
      <td${owned}>${METALS[id].name}${mark}</td>
      <td style="text-align:right">${formatPrice(today / unit)}</td>
      <td style="text-align:right;color:${colour};white-space:nowrap">${arrow} ${Math.abs(change).toFixed(0)}%</td>
      <td style="padding-left:10px">${sparkline(historyOf(id), colour)}</td>
      <td style="padding-left:10px;white-space:nowrap;color:#e0b25a">${needed[id] ? `🛰 ${formatNeed(id, needed[id])}` : ''}</td>
    </tr>`;
  });
  return `
    <table style="width:100%;border-collapse:collapse;font-size:12px;margin-bottom:10px">
      <tr style="opacity:.6"><td>${perGram ? 'metale szlachetne' : 'metal'}</td><td style="text-align:right">${perGram ? 'rub./g' : 'rub./kg'}</td><td style="text-align:right;padding-left:10px">od wczoraj</td><td style="padding-left:10px">ostatnie dni</td><td style="padding-left:10px">winda</td></tr>
      ${rows.join('')}
    </table>`;
}

export const formatPrice = (p) => (p >= 100 ? Math.round(p).toLocaleString('pl-PL') : p.toFixed(1).replace('.', ','));

// A tiny line chart of the history, as an inline picture.
function sparkline(values, colour) {
  const w = 90, h = 18;
  if (values.length < 2) return `<svg width="${w}" height="${h}"><line x1="0" y1="${h / 2}" x2="${w}" y2="${h / 2}" stroke="#5a5040" stroke-dasharray="2 2"/></svg>`;
  const lo = Math.min(...values), hi = Math.max(...values);
  const span = hi - lo || 1;
  const points = values.map((v, i) => `${(i / (values.length - 1)) * (w - 4) + 2},${h - 2 - ((v - lo) / span) * (h - 4)}`).join(' ');
  return `<svg width="${w}" height="${h}"><polyline points="${points}" fill="none" stroke="${colour}" stroke-width="1.5"/></svg>`;
}

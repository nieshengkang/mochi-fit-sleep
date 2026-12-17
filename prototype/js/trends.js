/* 04 按日期展示主观感受，08 只计算用户填写的卧床区间。 */
(function (A) {
  const point = { poor:45, fine:26, good:6 };
  const legend = Object.keys(point);
  const hm = minutes => Math.floor(minutes/60) + ':' + String(minutes%60).padStart(2,'0');
  const example = () => A.state.demo || A.night.isActive() || A.training.isActive() ? '' :
    `<button class="trend-example" data-action="scenario" data-slot="week" data-chart-page="${A.state.activePage}">一周示例 ›</button>`;

  // 每一天占用 50 个单位。相邻记录的曲线在边界取相同的高度和切线，缺记不补值。
  function ribbon(moods) {
    const gradients = legend.map(m => `<linearGradient id="wake-${m}" x2="0" y2="1">
      <stop stop-color="var(--wake-${m})"/><stop offset="1" stop-color="var(--wake-${m})" stop-opacity=".2"/>
    </linearGradient>`).join('');
    const paths = moods.map((m, i) => {
      if (!m) return '';
      const x = 50*i, right = x+50, y = point[m];
      const before = point[moods[i-1]], after = point[moods[i+1]];
      const leftEdge = before == null ? `M${x+1},${y+7} Q${x+1},${y} ${x+8},${y}` :
        `M${x},${(y+before)/2} Q${x+1},${y} ${x+11},${y}`;
      const rightEdge = after == null ? `H${right-8} Q${right-1},${y} ${right-1},${y+7}` :
        `H${right-11} Q${right-1},${y} ${right},${(y+after)/2}`;
      const top = leftEdge+' '+rightEdge;
      return `<path d="${top} V62 H${before == null ? x+1 : x} Z" fill="url(#wake-${m})"/>
        <path d="${top}" stroke="var(--wake-${m})" stroke-width="1.5" fill="none"/>`;
    }).join('');
    return `<svg viewBox="0 0 350 63" preserveAspectRatio="none" aria-hidden="true"><defs>${gradients}</defs>${paths}</svg>`;
  }
  function moods() {
    const days = A.recentDays(), entries = A.records().journals;
    const values = days.map(day => A.moodLabel(entries[day]?.mood) ? entries[day].mood : null);
    const count = values.filter(Boolean).length;
    return `<div class="wake-chart">
      <div class="trend-caption"><strong>近 7 天醒来感受</strong>
        ${count ? `<span>已记录 ${count} 晚</span>` : example()}</div>
      <div class="wake-plot">
        ${count ? ribbon(values) : '<span class="wake-empty">记下醒来的感受，看看这一周的变化</span>'}
        ${days.map((day,i) => `<button data-action="journal-day" data-day="${day}"
          aria-label="${A.dateLabel(day)}，${A.moodLabel(values[i]) || '未记录'}，查看晨记">
          ${!values[i] ? '<i></i>' : ''}<span>${day === A.dayKey() ? '今' : A.weekday(day)}</span>
        </button>`).join('')}
      </div>
      ${count ? `<div class="wake-legend">${legend.map(m => `<span><i style="--dot:var(--wake-${m})"></i>${A.moodLabel(m)}</span>`).join('')}</div>` : ''}
    </div>`;
  }

  function bed(days,entries,key) {
    const values = days.map(day => {
      const entry = entries[day];
      if (!Number.isFinite(entry?.bedAt) || !Number.isFinite(entry?.wakeAt) || entry.wakeAt <= entry.bedAt) return null;
      return Math.floor((entry.wakeAt-entry.bedAt)/60000);
    });
    const valid = values.filter(v => v != null);
    if (!valid.length) return `<div class="trend-caption bed-empty"><span>补充上床和起床时间后可看趋势</span>${example()}</div>`;
    const average = Math.floor(valid.reduce((sum,n)=>sum+n,0) / valid.length);
    const peak = Math.max(1,...valid);
    return `<div class="bed-trend">
      <div class="trend-caption"><strong>卧床时长 <small>小时 : 分钟</small></strong>
        <span class="bed-mean">平均 ${hm(average)}</span></div>
      <div class="bed-plot" style="--avg-ratio:${average/peak}">
      ${days.map((day,i) => {
        const v = values[i];
        const title = v == null ? '未填写时间' : `卧床 ${Math.floor(v/60)} 小时 ${v%60} 分钟`;
        return `<button data-action="journal-day" data-day="${day}" class="bed-point" aria-pressed="${day === key}"
          aria-label="${A.dateLabel(day)}，${title}" style="--ratio:${v/peak}">
          ${v == null ? '<span class="bed-gap"></span>' : `<span class="bed-value num">${hm(v)}</span><span class="bed-column"></span>`}
        </button>`;
      }).join('')}
      </div>
    </div>`;
  }
  A.trends = { moods, bed, example };
})(window.MochiApp);

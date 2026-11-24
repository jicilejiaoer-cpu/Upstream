// Production work may run in parallel even when the player's actions must be ordered.
export const storyDefaults: Record<
  string,
  { character: string; moment: string; gate: string; role: string }
> = {
  chen: {
    character: '老陈',
    moment: '第一幕 · 市场贴账',
    gate: '两笔方案都贴齐 → 老陈确认，烟火气 35',
    role: 'A',
  },
  water: {
    character: '茶农',
    moment: '库岸调查 · 开春后可补',
    gate: '先标记取样点，再对照监测单。水质与筹码不变',
    role: 'B',
  },
  charter: {
    character: '王家代表',
    moment: '第一幕 · 留意向与树下落印',
    gate: '意向可先登记。落印需已有意向且老陈已确认 → 筹码 6、否决印 2',
    role: 'C',
  },
  verify: {
    character: '全组',
    moment: '开春 · 整章回访',
    gate: 'A 与 C 办妥即可开春，B 可补访。茶宿要求澄澈度达到 61',
    role: '',
  },
};

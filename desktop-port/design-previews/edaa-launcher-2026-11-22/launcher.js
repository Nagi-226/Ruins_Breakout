'use strict';
// Standalone visual study. Values remain in this page and never touch Godot state.
const terminal = document.querySelector('#terminal');
const screens = [...document.querySelectorAll('.screen')];
const levels = {
  c1m1: { title:'城中村南段', english:'OLD TOWN SOUTH', code:'C1M1', tier:'blue', tier_text:'蓝色威胁', map:'minimap_street.png', brief:'主街与 T 字横街，巷弄深处仍在放电。取证终端散在二层与车库。', area:'主街 120m + 南延走廊', targets:'人类寄生体 · 孢子', response:'三级响应', unlocked:true },
  c1m2: { title:'仓库区', english:'DISTRICT B', code:'C1M2', tier:'purple', tier_text:'紫色威胁', map:'minimap_district_b.png', brief:'货区庭院与巨型仓库。JB-02 装甲车后舱可领装，夹层通向屋顶。', area:'460 × 320 m', targets:'人类寄生体 30 · 孢子 24 · 二次变异体 10', response:'二级响应', unlocked:false },
  range: { title:'综合武器靶场', english:'WEAPONS RANGE', code:'RANGE', tier:'gray', tier_text:'训练区域', map:'minimap_range.png', brief:'全武器解锁的实弹校准场。非正式场景，不计入任务进度。', area:'灰盒竞技场', targets:'靶标', response:'非正式作业', unlocked:true }
};
let current_screen = 'home';
let current_level = 'c1m1';
let comparison = 'codex';
let intro_timer;
let toast_timer;

function show_screen(name, focus = true) {
  current_screen = name;
  screens.forEach(screen => screen.classList.toggle('active', screen.id === name));
  terminal.classList.toggle('workspace_mode', name !== 'home' && name !== 'minimax');
  terminal.classList.toggle('minimax_mode', name === 'minimax');
  if (focus) {
    const target = document.querySelector(`#${name} button:not(:disabled)`);
    if (target) target.focus({ preventScroll: true });
  }
}

function select_level(id) {
  if (!levels[id]) return;
  current_level = id;
  const level = levels[id];
  document.querySelectorAll('[data-level]').forEach(button => {
    const selected = button.dataset.level === id;
    button.classList.toggle('selected', selected);
    button.setAttribute('aria-pressed', String(selected));
  });
  const values = { detail_title:level.title, detail_english:level.english, detail_brief:level.brief, detail_area:level.area, detail_targets:level.targets, detail_response:level.response, map_code:level.code };
  Object.entries(values).forEach(([key,value]) => document.getElementById(key).textContent = value);
  const map = document.querySelector('#mission_map');
  map.src = `assets/${level.map}`;
  map.alt = `${level.title}离线战术底图局部`;
  map.style.objectPosition = id === 'c1m1' ? 'center 70%' : 'center';
  const tier = document.querySelector('#detail_tier');
  tier.className = `tier ${level.tier}`;
  tier.textContent = level.tier_text;
  document.querySelector('#deploy_button').disabled = !level.unlocked;
  document.querySelector('#deploy_button').innerHTML = level.unlocked ? '确认部署 <span>↗</span>' : '区域未解锁 <span>⌑</span>';
  document.querySelector('#deployment_note').textContent = level.unlocked ? '行动资料已就绪' : '完成城中村南段后开放部署';
}

function show_dialog(title, text) {
  document.querySelector('#dialog_title').textContent = title;
  document.querySelector('#dialog_body').textContent = text;
  document.querySelector('#preview_dialog').showModal();
}

function toast(text) {
  const element = document.querySelector('#toast');
  element.textContent = text;
  element.classList.add('visible');
  clearTimeout(toast_timer);
  toast_timer = setTimeout(() => element.classList.remove('visible'), 2600);
}

function update_parameter(input) {
  if (input.type === 'checkbox') {
    input.parentElement.querySelector('.toggle_text').textContent = input.checked ? '开启' : '关闭';
    return;
  }
  const output = input.parentElement.querySelector('output');
  const value = Number(input.value);
  const audio = !!input.closest('#audio_parameters');
  output.value = input.max === '100' ? `${value}°` : audio && input.max === '1' ? `${Math.round(value * 100)}%` : input.step === '0.1' ? value.toFixed(1) : value.toFixed(2);
}

const actions = {
  home: () => show_screen(comparison === 'minimax' ? 'minimax' : 'home'),
  new_operation: () => { select_level('c1m1'); show_dialog('开始新作业', '进入 C1M1 · 城中村南段。当前为界面设计预览，确认交互不启动关卡，也不覆盖作业记录。'); },
  missions: () => show_screen('missions'),
  settings: () => show_screen('settings'),
  credits: () => show_screen('credits'),
  archive: () => show_screen('archive'),
  exit: () => show_dialog('断开终端连接', '正式游戏在确认后退出；本设计预览保留窗口，便于继续比较。'),
  deploy: () => { const level = levels[current_level]; if(level.unlocked) show_dialog('部署确认', `${level.code} · ${level.title}。部署交互已展示；当前为视觉原型，尚未连接 Godot 关卡加载。`); },
  reset_settings: () => { document.querySelectorAll('.parameter_row input').forEach(input => { if(input.type === 'checkbox') input.checked = input.dataset.default === 'true'; else input.value = input.dataset.default; update_parameter(input); }); document.querySelector('#settings_status').textContent = '当前参数 / 默认配置'; toast('已恢复默认参数'); }
};

document.querySelectorAll('[data-action]').forEach(button => button.addEventListener('click', () => actions[button.dataset.action]?.()));
document.querySelectorAll('[data-level]').forEach(button => button.addEventListener('click', () => select_level(button.dataset.level)));
document.querySelectorAll('[data-settings]').forEach(button => button.addEventListener('click', () => {
  document.querySelectorAll('[data-settings]').forEach(item => item.classList.toggle('selected', item === button));
  document.querySelectorAll('.parameter_group').forEach(group => group.classList.toggle('active', group.id === `${button.dataset.settings}_parameters`));
  document.querySelector('#parameter_title').textContent = button.dataset.settings === 'control' ? '控制与视图' : '音频';
}));
document.querySelectorAll('.parameter_row input').forEach(input => input.addEventListener('input', () => { update_parameter(input); document.querySelector('#settings_status').textContent = '参数已更新 / 本次预览会话'; }));

function set_comparison(value) {
  comparison = value;
  ['codex','minimax'].forEach(id => { const button = document.querySelector(`#${id}_view`); button.classList.toggle('selected', value === id); button.setAttribute('aria-pressed', String(value === id)); });
  show_screen(value === 'codex' ? 'home' : 'minimax', false);
}
document.querySelector('#codex_view').addEventListener('click', () => set_comparison('codex'));
document.querySelector('#minimax_view').addEventListener('click', () => set_comparison('minimax'));

function close_intro() { document.querySelector('#intro').hidden = true; clearTimeout(intro_timer); show_screen(comparison === 'codex' ? 'home' : 'minimax', false); }
document.querySelector('#replay_intro').addEventListener('click', () => { const intro = document.querySelector('#intro'); clearTimeout(intro_timer); intro.hidden = false; intro_timer = setTimeout(close_intro, 6200); });
document.querySelector('#skip_intro').addEventListener('click', close_intro);
document.querySelector('#intro').addEventListener('click', close_intro);
document.addEventListener('keydown', event => {
  if (!document.querySelector('#intro').hidden) { event.preventDefault(); close_intro(); return; }
  if (document.querySelector('dialog[open]')) return;
  if (event.key === 'Escape' && current_screen !== 'home' && current_screen !== 'minimax') { event.preventDefault(); actions.home(); return; }
  if (event.target.matches('input')) return;
  const direction = {ArrowDown:1,ArrowUp:-1,w:-1,s:1}[event.key];
  if (!direction) return;
  const area = document.querySelector(`#${current_screen} .menu, #${current_screen} .mission_list, #${current_screen} .minimax_left nav`);
  if (!area) return;
  const buttons = [...area.querySelectorAll('button:not(:disabled)')];
  let index = buttons.indexOf(document.activeElement);
  index = index < 0 ? (direction > 0 ? 0 : buttons.length - 1) : (index + direction + buttons.length) % buttons.length;
  buttons[index]?.focus();
  event.preventDefault();
});

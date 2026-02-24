import { Hono } from "hono";

const admin = new Hono();

admin.get("/", (c) => {
  const supabaseUrl = process.env.EXPO_PUBLIC_SUPABASE_URL || "";
  const supabaseKey = process.env.EXPO_PUBLIC_SUPABASE_ANON_KEY || "";

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>FaceOff Academy Admin Portal</title>
<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/dist/umd/supabase.min.js"><\/script>
<style>
  :root {
    --bg: #0C0C0E;
    --card: #1A1A1E;
    --card-hover: #222226;
    --gold: #D4A843;
    --gold-dim: rgba(212,168,67,0.15);
    --gold-bright: #E8C45A;
    --border: #2A2A2E;
    --text: #F5F5F7;
    --text-secondary: #8E8E93;
    --text-tertiary: #636366;
    --red: #FF453A;
    --green: #30D158;
    --blue: #0A84FF;
    --purple: #BF5AF2;
    --radius: 12px;
    --radius-sm: 8px;
  }
  * { margin:0; padding:0; box-sizing:border-box; }
  body {
    font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Display', 'Segoe UI', Roboto, sans-serif;
    background: var(--bg);
    color: var(--text);
    min-height: 100vh;
  }
  a { color: var(--gold); text-decoration: none; }
  a:hover { color: var(--gold-bright); }
  .header {
    background: linear-gradient(135deg, #141416 0%, #1A1A1E 100%);
    border-bottom: 1px solid var(--border);
    padding: 20px 32px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    position: sticky;
    top: 0;
    z-index: 100;
    backdrop-filter: blur(20px);
  }
  .header-left { display: flex; align-items: center; gap: 14px; }
  .logo-icon {
    width: 40px; height: 40px;
    background: var(--gold-dim);
    border-radius: 10px;
    display: flex; align-items: center; justify-content: center;
    font-size: 20px;
  }
  .header h1 { font-size: 20px; font-weight: 700; letter-spacing: -0.3px; }
  .header h1 span { color: var(--gold); }
  .header-right { display: flex; align-items: center; gap: 12px; }
  .refresh-btn {
    background: var(--card); border: 1px solid var(--border); color: var(--text-secondary);
    padding: 8px 16px; border-radius: var(--radius-sm); cursor: pointer; font-size: 13px; transition: all 0.2s;
  }
  .refresh-btn:hover { background: var(--card-hover); color: var(--text); }
  .last-updated { font-size: 12px; color: var(--text-tertiary); }
  .tabs {
    display: flex; gap: 4px; padding: 16px 32px 0;
    border-bottom: 1px solid var(--border); background: var(--bg);
  }
  .tab {
    padding: 10px 20px; cursor: pointer; font-size: 14px; font-weight: 600;
    color: var(--text-secondary); border-bottom: 2px solid transparent;
    transition: all 0.2s; display: flex; align-items: center; gap: 8px;
  }
  .tab:hover { color: var(--text); }
  .tab.active { color: var(--gold); border-bottom-color: var(--gold); }
  .tab .badge {
    background: var(--gold-dim); color: var(--gold); font-size: 11px;
    font-weight: 700; padding: 2px 8px; border-radius: 10px;
  }
  .content { padding: 24px 32px; max-width: 1400px; margin: 0 auto; }
  .panel { display: none; }
  .panel.active { display: block; }
  .stats-grid {
    display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
    gap: 16px; margin-bottom: 24px;
  }
  .stat-card {
    background: var(--card); border: 1px solid var(--border); border-radius: var(--radius);
    padding: 20px; transition: transform 0.15s, border-color 0.2s;
  }
  .stat-card:hover { transform: translateY(-2px); border-color: var(--gold-dim); }
  .stat-card .stat-icon { font-size: 24px; margin-bottom: 12px; }
  .stat-card .stat-value { font-size: 32px; font-weight: 800; letter-spacing: -1px; line-height: 1; }
  .stat-card .stat-label { font-size: 13px; color: var(--text-secondary); margin-top: 4px; }
  .stat-card.gold .stat-value { color: var(--gold); }
  .stat-card.blue .stat-value { color: var(--blue); }
  .stat-card.green .stat-value { color: var(--green); }
  .stat-card.purple .stat-value { color: var(--purple); }
  .toolbar {
    display: flex; gap: 12px; margin-bottom: 20px; flex-wrap: wrap; align-items: center;
  }
  .search-box { flex: 1; min-width: 250px; position: relative; }
  .search-box input {
    width: 100%; background: var(--card); border: 1px solid var(--border);
    border-radius: var(--radius-sm); padding: 10px 14px 10px 38px;
    color: var(--text); font-size: 14px; outline: none; transition: border-color 0.2s;
  }
  .search-box input:focus { border-color: var(--gold); }
  .search-box input::placeholder { color: var(--text-tertiary); }
  .search-box::before {
    content: '\\1F50D'; position: absolute; left: 12px; top: 50%;
    transform: translateY(-50%); font-size: 14px;
  }
  select {
    background: var(--card); border: 1px solid var(--border); border-radius: var(--radius-sm);
    padding: 10px 14px; color: var(--text); font-size: 13px; cursor: pointer; outline: none;
  }
  select:focus { border-color: var(--gold); }
  .result-count { font-size: 13px; color: var(--text-tertiary); margin-left: auto; }
  .table-wrap {
    background: var(--card); border: 1px solid var(--border);
    border-radius: var(--radius); overflow: hidden; overflow-x: auto;
  }
  table { width: 100%; border-collapse: collapse; }
  thead th {
    text-align: left; padding: 12px 16px; font-size: 12px; font-weight: 600;
    color: var(--text-secondary); text-transform: uppercase; letter-spacing: 0.5px;
    border-bottom: 1px solid var(--border); background: rgba(255,255,255,0.02);
    cursor: pointer; user-select: none; white-space: nowrap;
  }
  thead th:hover { color: var(--gold); }
  thead th .sort-arrow { margin-left: 4px; font-size: 10px; }
  tbody tr {
    border-bottom: 1px solid rgba(255,255,255,0.04); transition: background 0.15s; cursor: pointer;
  }
  tbody tr:hover { background: rgba(212,168,67,0.04); }
  tbody tr:last-child { border-bottom: none; }
  tbody td { padding: 12px 16px; font-size: 14px; vertical-align: middle; }
  .player-cell { display: flex; align-items: center; gap: 12px; }
  .avatar {
    width: 36px; height: 36px; border-radius: 50%; background: var(--gold-dim);
    display: flex; align-items: center; justify-content: center;
    font-size: 13px; font-weight: 700; color: var(--gold); flex-shrink: 0;
  }
  .player-name { font-weight: 600; line-height: 1.3; }
  .player-email { font-size: 12px; color: var(--text-tertiary); }
  .tag {
    display: inline-block; padding: 3px 10px; border-radius: 6px; font-size: 12px; font-weight: 600;
  }
  .tag-position { background: var(--gold-dim); color: var(--gold); }
  .tag-state { background: rgba(10,132,255,0.15); color: var(--blue); }
  .tag-grad { background: rgba(48,209,88,0.15); color: var(--green); }
  .tag-active { background: rgba(48,209,88,0.15); color: var(--green); }
  .tag-inactive { background: rgba(255,69,58,0.15); color: var(--red); }
  .reps-cell { font-weight: 700; color: var(--gold); font-variant-numeric: tabular-nums; }
  .modal-overlay {
    display: none; position: fixed; inset: 0; background: rgba(0,0,0,0.7);
    z-index: 200; justify-content: center; align-items: flex-start;
    padding: 40px 20px; overflow-y: auto;
  }
  .modal-overlay.open { display: flex; }
  .modal {
    background: var(--card); border: 1px solid var(--border); border-radius: 16px;
    width: 100%; max-width: 640px; overflow: hidden; animation: modalIn 0.25s ease-out;
  }
  @keyframes modalIn {
    from { opacity: 0; transform: translateY(20px) scale(0.97); }
    to { opacity: 1; transform: translateY(0) scale(1); }
  }
  .modal-header {
    padding: 24px; display: flex; align-items: flex-start; justify-content: space-between;
    border-bottom: 1px solid var(--border);
  }
  .modal-header .avatar { width: 56px; height: 56px; font-size: 20px; }
  .modal-header-info { flex: 1; margin-left: 16px; }
  .modal-header-info h2 { font-size: 20px; font-weight: 700; }
  .modal-header-info .tags { display: flex; gap: 6px; margin-top: 6px; flex-wrap: wrap; }
  .modal-close {
    background: rgba(255,255,255,0.08); border: none; color: var(--text-secondary);
    width: 32px; height: 32px; border-radius: 50%; cursor: pointer; font-size: 18px;
    display: flex; align-items: center; justify-content: center; transition: all 0.2s;
  }
  .modal-close:hover { background: rgba(255,255,255,0.15); color: var(--text); }
  .modal-body { padding: 24px; }
  .detail-section { margin-bottom: 20px; }
  .detail-section h3 {
    font-size: 13px; font-weight: 600; color: var(--text-secondary);
    text-transform: uppercase; letter-spacing: 0.5px; margin-bottom: 10px;
  }
  .detail-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
  .detail-item { background: rgba(255,255,255,0.03); padding: 12px; border-radius: var(--radius-sm); }
  .detail-item .label {
    font-size: 11px; color: var(--text-tertiary); text-transform: uppercase;
    letter-spacing: 0.4px; margin-bottom: 4px;
  }
  .detail-item .value { font-size: 14px; font-weight: 500; }
  .highlight-links { display: flex; flex-direction: column; gap: 8px; }
  .highlight-link {
    display: flex; align-items: center; gap: 10px; padding: 10px 14px;
    background: rgba(255,69,58,0.08); border-radius: var(--radius-sm);
    color: var(--text); transition: background 0.15s;
  }
  .highlight-link:hover { background: rgba(255,69,58,0.15); }
  .highlight-link .hl-icon { font-size: 16px; }
  .highlight-link .hl-num { font-weight: 600; }
  .highlight-link .hl-arrow { margin-left: auto; color: var(--gold); }
  .export-btn {
    background: var(--gold); color: #000; border: none; padding: 10px 20px;
    border-radius: var(--radius-sm); font-size: 13px; font-weight: 700;
    cursor: pointer; transition: all 0.2s; display: flex; align-items: center; gap: 6px;
  }
  .export-btn:hover { background: var(--gold-bright); transform: translateY(-1px); }
  .loading {
    display: flex; align-items: center; justify-content: center;
    padding: 80px 0; color: var(--text-secondary); gap: 10px;
  }
  .spinner {
    width: 20px; height: 20px; border: 2px solid var(--border);
    border-top-color: var(--gold); border-radius: 50%; animation: spin 0.8s linear infinite;
  }
  @keyframes spin { to { transform: rotate(360deg); } }
  @media (max-width: 768px) {
    .header { padding: 16px 20px; }
    .tabs { padding: 12px 20px 0; overflow-x: auto; }
    .tab { padding: 8px 14px; font-size: 13px; white-space: nowrap; }
    .content { padding: 20px; }
    .stats-grid { grid-template-columns: repeat(2, 1fr); }
    .detail-grid { grid-template-columns: 1fr; }
    .toolbar { flex-direction: column; }
    .search-box { min-width: 100%; }
    .result-count { margin-left: 0; }
  }
</style>
</head>
<body>

<div class="header">
  <div class="header-left">
    <div class="logo-icon">&#127949;</div>
    <h1>FaceOff <span>Academy</span> Admin</h1>
  </div>
  <div class="header-right">
    <span class="last-updated" id="lastUpdated"></span>
    <button class="refresh-btn" onclick="refreshData()">&#8635; Refresh</button>
  </div>
</div>

<div class="tabs">
  <div class="tab active" data-tab="overview" onclick="switchTab('overview')">&#128202; Overview</div>
  <div class="tab" data-tab="leaderboard" onclick="switchTab('leaderboard')">&#127942; Leaderboard <span class="badge" id="leaderboardCount">0</span></div>
  <div class="tab" data-tab="recruiting" onclick="switchTab('recruiting')">&#127891; Recruiting <span class="badge" id="recruitingCount">0</span></div>
  <div class="tab" data-tab="codes" onclick="switchTab('codes')">&#127873; Bonus Codes <span class="badge" id="codesCount">0</span></div>
</div>

<div class="content">
  <div class="panel active" id="panel-overview">
    <div class="stats-grid" id="overviewStats"></div>
    <h3 style="color:var(--text-secondary);font-size:14px;margin-bottom:16px;text-transform:uppercase;letter-spacing:0.5px;">Top 10 Players</h3>
    <div class="table-wrap">
      <table>
        <thead><tr><th>#</th><th>Player</th><th>State</th><th>Reps</th><th>Sessions</th><th>Minutes</th></tr></thead>
        <tbody id="overviewTopPlayers"></tbody>
      </table>
    </div>
  </div>

  <div class="panel" id="panel-leaderboard">
    <div class="toolbar">
      <div class="search-box"><input type="text" id="lbSearch" placeholder="Search by name or email..." oninput="filterLeaderboard()"></div>
      <select id="lbStateFilter" onchange="filterLeaderboard()"><option value="">All States</option></select>
      <button class="export-btn" onclick="exportCSV('leaderboard')">&#128229; Export CSV</button>
      <span class="result-count" id="lbResultCount"></span>
    </div>
    <div class="table-wrap">
      <table>
        <thead><tr>
          <th onclick="sortLeaderboard('rank')"># <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortLeaderboard('name')">Player <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortLeaderboard('state')">State <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortLeaderboard('reps')">Reps <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortLeaderboard('sessions')">Sessions <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortLeaderboard('minutes')">Minutes <span class="sort-arrow">&#8597;</span></th>
          <th>Last Active</th>
        </tr></thead>
        <tbody id="lbTableBody"></tbody>
      </table>
    </div>
  </div>

  <div class="panel" id="panel-recruiting">
    <div class="toolbar">
      <div class="search-box"><input type="text" id="recSearch" placeholder="Search players, schools, clubs..." oninput="filterRecruiting()"></div>
      <select id="recPositionFilter" onchange="filterRecruiting()">
        <option value="">All Positions</option><option>FOGO</option><option>Midfield</option><option>Attack</option><option>Defense</option><option>Goalie</option>
      </select>
      <select id="recStateFilter" onchange="filterRecruiting()"><option value="">All States</option></select>
      <select id="recCoachFilter" onchange="filterRecruiting()"><option value="">All Coaches</option></select>
      <select id="recGradFilter" onchange="filterRecruiting()"><option value="">All Grad Years</option></select>
      <button class="export-btn" onclick="exportCSV('recruiting')">&#128229; Export CSV</button>
      <span class="result-count" id="recResultCount"></span>
    </div>
    <div class="table-wrap">
      <table>
        <thead><tr>
          <th onclick="sortRecruiting('name')">Player <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortRecruiting('position')">Position <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortRecruiting('grad')">Grad Year <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortRecruiting('state')">State <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortRecruiting('school')">High School <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortRecruiting('club')">Club <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortRecruiting('coach')">FOA Coach <span class="sort-arrow">&#8597;</span></th>
          <th onclick="sortRecruiting('reps')">Reps <span class="sort-arrow">&#8597;</span></th>
        </tr></thead>
        <tbody id="recTableBody"></tbody>
      </table>
    </div>
  </div>

  <div class="panel" id="panel-codes">
    <div class="toolbar">
      <div class="search-box"><input type="text" id="codeSearch" placeholder="Search codes..." oninput="filterCodes()"></div>
      <select id="codeStatusFilter" onchange="filterCodes()">
        <option value="">All Status</option><option value="active">Active</option><option value="inactive">Inactive</option>
      </select>
      <span class="result-count" id="codeResultCount"></span>
    </div>
    <div class="table-wrap">
      <table>
        <thead><tr><th>Code</th><th>Description</th><th>Discount</th><th>Status</th><th>Target</th><th>Created</th><th>Expires</th></tr></thead>
        <tbody id="codeTableBody"></tbody>
      </table>
    </div>
  </div>
</div>

<div class="modal-overlay" id="playerModal" onclick="if(event.target===this)closeModal()">
  <div class="modal">
    <div class="modal-header">
      <div class="avatar" id="modalAvatar"></div>
      <div class="modal-header-info">
        <h2 id="modalName"></h2>
        <div class="tags" id="modalTags"></div>
      </div>
      <button class="modal-close" onclick="closeModal()">&#10005;</button>
    </div>
    <div class="modal-body" id="modalBody"></div>
  </div>
</div>

<script>
const SUPABASE_URL = '${supabaseUrl}';
const SUPABASE_KEY = '${supabaseKey}';
const sb = supabase.createClient(SUPABASE_URL, SUPABASE_KEY);

let leaderboardData = [];
let playerProfilesData = [];
let bonusCodesData = [];
let lbSortField = 'reps';
let lbSortAsc = false;
let recSortField = 'name';
let recSortAsc = true;

function switchTab(tab) {
  document.querySelectorAll('.tab').forEach(function(t) { t.classList.remove('active'); });
  document.querySelectorAll('.panel').forEach(function(p) { p.classList.remove('active'); });
  document.querySelector('[data-tab="'+tab+'"]').classList.add('active');
  document.getElementById('panel-'+tab).classList.add('active');
}

async function loadData() {
  var results = await Promise.all([
    sb.from('leaderboard').select('*').order('total_reps', { ascending: false }).limit(500),
    sb.from('player_profiles').select('*').order('updated_at', { ascending: false }),
    sb.from('bonus_codes').select('*').order('created_at', { ascending: false })
  ]);
  leaderboardData = results[0].data || [];
  playerProfilesData = results[1].data || [];
  bonusCodesData = results[2].data || [];

  document.getElementById('leaderboardCount').textContent = leaderboardData.length;
  document.getElementById('recruitingCount').textContent = playerProfilesData.length;
  document.getElementById('codesCount').textContent = bonusCodesData.length;
  document.getElementById('lastUpdated').textContent = 'Updated ' + new Date().toLocaleTimeString();

  populateFilters();
  renderOverview();
  filterLeaderboard();
  filterRecruiting();
  filterCodes();
}

function populateFilters() {
  var lbStates = Array.from(new Set(leaderboardData.map(function(e){return e.state}).filter(Boolean))).sort();
  var lbSel = document.getElementById('lbStateFilter');
  lbSel.innerHTML = '<option value="">All States</option>' + lbStates.map(function(s){return '<option>'+s+'</option>'}).join('');

  var recStates = Array.from(new Set(playerProfilesData.map(function(e){return e.state}).filter(Boolean))).sort();
  var recSel = document.getElementById('recStateFilter');
  recSel.innerHTML = '<option value="">All States</option>' + recStates.map(function(s){return '<option>'+s+'</option>'}).join('');

  var coaches = Array.from(new Set(playerProfilesData.map(function(e){return e.foa_coach}).filter(Boolean))).sort();
  var coachSel = document.getElementById('recCoachFilter');
  coachSel.innerHTML = '<option value="">All Coaches</option>' + coaches.map(function(c){return '<option>'+c+'</option>'}).join('');

  var grads = Array.from(new Set(playerProfilesData.map(function(e){return e.graduation_year}).filter(Boolean))).sort();
  var gradSel = document.getElementById('recGradFilter');
  gradSel.innerHTML = '<option value="">All Grad Years</option>' + grads.map(function(g){return '<option>'+g+'</option>'}).join('');
}

function renderOverview() {
  var totalPlayers = leaderboardData.length;
  var totalReps = leaderboardData.reduce(function(s,e){return s + (e.total_reps||0)}, 0);
  var totalSessions = leaderboardData.reduce(function(s,e){return s + (e.total_sessions||0)}, 0);
  var totalMinutes = leaderboardData.reduce(function(s,e){return s + (e.total_minutes||0)}, 0);
  var uniqueStates = new Set(leaderboardData.map(function(e){return e.state}).filter(Boolean)).size;
  var totalProfiles = playerProfilesData.length;

  document.getElementById('overviewStats').innerHTML =
    statCard('&#128101;', totalPlayers, 'Total Players', 'blue') +
    statCard('&#128260;', totalReps.toLocaleString(), 'Total Reps', 'gold') +
    statCard('&#128203;', totalSessions.toLocaleString(), 'Total Sessions', 'green') +
    statCard('&#9201;', Math.round(totalMinutes).toLocaleString(), 'Total Minutes', 'purple') +
    statCard('&#128506;', uniqueStates, 'States', 'blue') +
    statCard('&#127891;', totalProfiles, 'Recruit Profiles', 'gold');

  var top10 = leaderboardData.slice(0, 10);
  document.getElementById('overviewTopPlayers').innerHTML = top10.map(function(e, i) {
    return '<tr><td style="font-weight:700;color:'+(i<3?'var(--gold)':'var(--text-secondary)')+'">'+(i+1)+'</td>' +
    '<td><div class="player-cell"><div class="avatar">'+getInitials(e.user_name||e.user_email)+'</div>' +
    '<div><div class="player-name">'+esc(e.user_name||'\\u2014')+'</div><div class="player-email">'+esc(e.user_email)+'</div></div></div></td>' +
    '<td>'+(e.state ? '<span class="tag tag-state">'+esc(e.state)+'</span>' : '\\u2014')+'</td>' +
    '<td class="reps-cell">'+(e.total_reps||0).toLocaleString()+'</td>' +
    '<td>'+(e.total_sessions||0)+'</td>' +
    '<td>'+Math.round(e.total_minutes||0)+'</td></tr>';
  }).join('');
}

function statCard(icon, value, label, color) {
  return '<div class="stat-card '+color+'"><div class="stat-icon">'+icon+'</div><div class="stat-value">'+value+'</div><div class="stat-label">'+label+'</div></div>';
}

function filterLeaderboard() {
  var search = document.getElementById('lbSearch').value.toLowerCase();
  var state = document.getElementById('lbStateFilter').value;
  var data = leaderboardData.filter(function(e) {
    var matchSearch = !search || (e.user_name||'').toLowerCase().indexOf(search) >= 0 || e.user_email.toLowerCase().indexOf(search) >= 0;
    var matchState = !state || e.state === state;
    return matchSearch && matchState;
  });
  data = sortData(data, lbSortField, lbSortAsc, 'lb');
  document.getElementById('lbResultCount').textContent = data.length + ' player' + (data.length===1?'':'s');
  document.getElementById('lbTableBody').innerHTML = data.map(function(e, i) {
    return '<tr><td style="font-weight:700;color:'+(i<3?'var(--gold)':'var(--text-secondary)')+'">'+(i+1)+'</td>' +
    '<td><div class="player-cell"><div class="avatar">'+getInitials(e.user_name||e.user_email)+'</div>' +
    '<div><div class="player-name">'+esc(e.user_name||'\\u2014')+'</div><div class="player-email">'+esc(e.user_email)+'</div></div></div></td>' +
    '<td>'+(e.state ? '<span class="tag tag-state">'+esc(e.state)+'</span>' : '\\u2014')+'</td>' +
    '<td class="reps-cell">'+(e.total_reps||0).toLocaleString()+'</td>' +
    '<td>'+(e.total_sessions||0)+'</td>' +
    '<td>'+Math.round(e.total_minutes||0)+'</td>' +
    '<td style="color:var(--text-tertiary);font-size:13px">'+(e.last_active ? new Date(e.last_active).toLocaleDateString() : '\\u2014')+'</td></tr>';
  }).join('') || emptyRow(7, 'No players found');
}

function filterRecruiting() {
  var search = document.getElementById('recSearch').value.toLowerCase();
  var pos = document.getElementById('recPositionFilter').value;
  var state = document.getElementById('recStateFilter').value;
  var coach = document.getElementById('recCoachFilter').value;
  var grad = document.getElementById('recGradFilter').value;

  var data = playerProfilesData.filter(function(e) {
    var matchSearch = !search ||
      (e.name||'').toLowerCase().indexOf(search) >= 0 ||
      (e.user_email||'').toLowerCase().indexOf(search) >= 0 ||
      (e.high_school||'').toLowerCase().indexOf(search) >= 0 ||
      (e.club_team||'').toLowerCase().indexOf(search) >= 0;
    var matchPos = !pos || e.position === pos;
    var matchState = !state || e.state === state;
    var matchCoach = !coach || e.foa_coach === coach;
    var matchGrad = !grad || e.graduation_year === grad;
    return matchSearch && matchPos && matchState && matchCoach && matchGrad;
  });
  data = sortData(data, recSortField, recSortAsc, 'rec');
  document.getElementById('recResultCount').textContent = data.length + ' player' + (data.length===1?'':'s');
  document.getElementById('recTableBody').innerHTML = data.map(function(e) {
    return '<tr onclick="openPlayerModal(\\'' + e.id + '\\')">' +
    '<td><div class="player-cell"><div class="avatar">'+getInitials(e.name||e.user_email)+'</div>' +
    '<div><div class="player-name">'+esc(e.name||'\\u2014')+'</div><div class="player-email">'+esc(e.user_email)+'</div></div></div></td>' +
    '<td>'+(e.position ? '<span class="tag tag-position">'+esc(e.position)+'</span>' : '\\u2014')+'</td>' +
    '<td>'+(e.graduation_year ? '<span class="tag tag-grad">'+esc(e.graduation_year)+'</span>' : '\\u2014')+'</td>' +
    '<td>'+(e.state ? '<span class="tag tag-state">'+esc(e.state)+'</span>' : '\\u2014')+'</td>' +
    '<td>'+esc(e.high_school||'\\u2014')+'</td>' +
    '<td>'+esc(e.club_team||'\\u2014')+'</td>' +
    '<td>'+esc(e.foa_coach||'\\u2014')+'</td>' +
    '<td class="reps-cell">'+(e.total_reps||0).toLocaleString()+'</td></tr>';
  }).join('') || emptyRow(8, 'No player profiles found');
}

function filterCodes() {
  var search = document.getElementById('codeSearch').value.toLowerCase();
  var status = document.getElementById('codeStatusFilter').value;
  var data = bonusCodesData.filter(function(e) {
    var matchSearch = !search || e.code.toLowerCase().indexOf(search) >= 0 || (e.description||'').toLowerCase().indexOf(search) >= 0;
    var matchStatus = !status || (status === 'active' ? e.is_active : !e.is_active);
    return matchSearch && matchStatus;
  });
  document.getElementById('codeResultCount').textContent = data.length + ' code' + (data.length===1?'':'s');
  document.getElementById('codeTableBody').innerHTML = data.map(function(e) {
    return '<tr>' +
    '<td style="font-weight:700;font-family:monospace;letter-spacing:1px">'+esc(e.code)+'</td>' +
    '<td>'+esc(e.description||'\\u2014')+'</td>' +
    '<td style="font-weight:600">'+e.discount+'%</td>' +
    '<td>'+(e.is_active ? '<span class="tag tag-active">Active</span>' : '<span class="tag tag-inactive">Inactive</span>')+'</td>' +
    '<td style="font-size:13px;color:var(--text-secondary)">'+esc(e.target_email||'All')+'</td>' +
    '<td style="font-size:13px;color:var(--text-tertiary)">'+(e.created_at ? new Date(e.created_at).toLocaleDateString() : '\\u2014')+'</td>' +
    '<td style="font-size:13px;color:var(--text-tertiary)">'+(e.expires_at ? new Date(e.expires_at).toLocaleDateString() : 'Never')+'</td></tr>';
  }).join('') || emptyRow(7, 'No bonus codes found');
}

function openPlayerModal(id) {
  var p = playerProfilesData.find(function(e) { return e.id === id; });
  if (!p) return;
  document.getElementById('modalAvatar').textContent = getInitials(p.name || p.user_email);
  document.getElementById('modalName').textContent = p.name || 'No Name';
  document.getElementById('modalTags').innerHTML =
    (p.position ? '<span class="tag tag-position">'+esc(p.position)+'</span>' : '') +
    (p.graduation_year ? '<span class="tag tag-grad">Class of '+esc(p.graduation_year)+'</span>' : '') +
    (p.state ? '<span class="tag tag-state">'+esc(p.state)+'</span>' : '');

  var links = [p.highlight_link_1, p.highlight_link_2, p.highlight_link_3].filter(function(l) { return l && l.trim(); });

  document.getElementById('modalBody').innerHTML =
    '<div class="detail-section"><h3>Contact Information</h3><div class="detail-grid">' +
    detailItem('Account Email', esc(p.user_email)) +
    detailItem('Recruiting Email', esc(p.contact_email || '\\u2014')) +
    detailItem('Cell Phone', esc(p.cell_phone || '\\u2014')) +
    '</div></div>' +
    '<div class="detail-section"><h3>Lacrosse Information</h3><div class="detail-grid">' +
    detailItem('High School', esc(p.high_school || '\\u2014')) +
    detailItem('Club Team', esc(p.club_team || '\\u2014')) +
    detailItem('FOA Coach', esc(p.foa_coach || '\\u2014')) +
    detailItem('State', esc(p.state || '\\u2014')) +
    '</div></div>' +
    '<div class="detail-section"><h3>Training Stats</h3><div class="detail-grid">' +
    detailItem('Total Reps', (p.total_reps||0).toLocaleString()) +
    detailItem('Practice Minutes', Math.round(p.total_practice_minutes||0).toLocaleString()) +
    '</div></div>' +
    (links.length > 0 ? '<div class="detail-section"><h3>Highlight Tapes</h3><div class="highlight-links">' +
    links.map(function(l,i) { return '<a href="'+l.trim()+'" target="_blank" rel="noopener" class="highlight-link"><span class="hl-icon">&#9654;</span><span class="hl-num">Highlight #'+(i+1)+'</span><span class="hl-arrow">&#8599;</span></a>'; }).join('') +
    '</div></div>' : '');

  document.getElementById('playerModal').classList.add('open');
}

function closeModal() {
  document.getElementById('playerModal').classList.remove('open');
}

function sortLeaderboard(field) {
  if (lbSortField === field) lbSortAsc = !lbSortAsc;
  else { lbSortField = field; lbSortAsc = field === 'name' || field === 'state'; }
  filterLeaderboard();
}

function sortRecruiting(field) {
  if (recSortField === field) recSortAsc = !recSortAsc;
  else { recSortField = field; recSortAsc = true; }
  filterRecruiting();
}

function sortData(data, field, asc, type) {
  return data.slice().sort(function(a, b) {
    var va, vb;
    if (type === 'lb') {
      switch(field) {
        case 'name': va = (a.user_name||'').toLowerCase(); vb = (b.user_name||'').toLowerCase(); break;
        case 'state': va = a.state||''; vb = b.state||''; break;
        case 'reps': va = a.total_reps||0; vb = b.total_reps||0; break;
        case 'sessions': va = a.total_sessions||0; vb = b.total_sessions||0; break;
        case 'minutes': va = a.total_minutes||0; vb = b.total_minutes||0; break;
        default: va = a.total_reps||0; vb = b.total_reps||0;
      }
    } else {
      switch(field) {
        case 'name': va = (a.name||'').toLowerCase(); vb = (b.name||'').toLowerCase(); break;
        case 'position': va = a.position||''; vb = b.position||''; break;
        case 'grad': va = a.graduation_year||''; vb = b.graduation_year||''; break;
        case 'state': va = a.state||''; vb = b.state||''; break;
        case 'school': va = (a.high_school||'').toLowerCase(); vb = (b.high_school||'').toLowerCase(); break;
        case 'club': va = (a.club_team||'').toLowerCase(); vb = (b.club_team||'').toLowerCase(); break;
        case 'coach': va = (a.foa_coach||'').toLowerCase(); vb = (b.foa_coach||'').toLowerCase(); break;
        case 'reps': va = a.total_reps||0; vb = b.total_reps||0; break;
        default: va = (a.name||'').toLowerCase(); vb = (b.name||'').toLowerCase();
      }
    }
    if (va < vb) return asc ? -1 : 1;
    if (va > vb) return asc ? 1 : -1;
    return 0;
  });
}

function exportCSV(type) {
  var csv = '';
  var filename = '';
  if (type === 'leaderboard') {
    csv = 'Rank,Name,Email,State,Reps,Sessions,Minutes,Last Active\\n';
    leaderboardData.forEach(function(e, i) {
      csv += (i+1)+','+csvEscape(e.user_name)+','+csvEscape(e.user_email)+','+csvEscape(e.state)+','+(e.total_reps||0)+','+(e.total_sessions||0)+','+Math.round(e.total_minutes||0)+','+(e.last_active||'')+'\\n';
    });
    filename = 'foa_leaderboard_'+dateStr()+'.csv';
  } else {
    csv = 'Name,Email,Contact Email,Phone,Position,Grad Year,State,High School,Club Team,FOA Coach,Reps,Minutes,Highlight 1,Highlight 2,Highlight 3\\n';
    playerProfilesData.forEach(function(e) {
      csv += csvEscape(e.name)+','+csvEscape(e.user_email)+','+csvEscape(e.contact_email)+','+csvEscape(e.cell_phone)+','+csvEscape(e.position)+','+csvEscape(e.graduation_year)+','+csvEscape(e.state)+','+csvEscape(e.high_school)+','+csvEscape(e.club_team)+','+csvEscape(e.foa_coach)+','+(e.total_reps||0)+','+Math.round(e.total_practice_minutes||0)+','+csvEscape(e.highlight_link_1)+','+csvEscape(e.highlight_link_2)+','+csvEscape(e.highlight_link_3)+'\\n';
    });
    filename = 'foa_recruiting_'+dateStr()+'.csv';
  }
  var blob = new Blob([csv], { type: 'text/csv' });
  var a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = filename;
  a.click();
}

function csvEscape(v) { v = v||''; return v.indexOf(',') >= 0 || v.indexOf('"') >= 0 ? '"'+v.replace(/"/g,'""')+'"' : v; }
function dateStr() { return new Date().toISOString().slice(0,10); }

function getInitials(name) {
  var parts = (name||'?').split(/[\\s@]+/);
  var f = (parts[0]||'?')[0]||'';
  var l = parts.length > 1 ? (parts[parts.length-1]||'')[0]||'' : '';
  return (f+l).toUpperCase() || '?';
}

function esc(s) {
  var d = document.createElement('div');
  d.textContent = s;
  return d.innerHTML;
}

function detailItem(label, value) {
  return '<div class="detail-item"><div class="label">'+label+'</div><div class="value">'+value+'</div></div>';
}

function emptyRow(cols, msg) {
  return '<tr><td colspan="'+cols+'" style="text-align:center;padding:40px;color:var(--text-secondary)">'+msg+'</td></tr>';
}

async function refreshData() {
  document.getElementById('lastUpdated').textContent = 'Refreshing...';
  await loadData();
}

document.addEventListener('keydown', function(e) { if (e.key === 'Escape') closeModal(); });

loadData();
<\/script>
</body>
</html>`;

  return c.html(html);
});

export default admin;

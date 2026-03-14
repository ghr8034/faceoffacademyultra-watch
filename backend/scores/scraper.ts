import { Hono } from "hono";
import { cors } from "hono/cors";

const app = new Hono();

app.use("*", cors());

const SEASON_DIVISION_IDS: Record<string, number> = {
  d1: 18723,
  d2: 18724,
  d3: 18725,
};

const NCAA_API_BASE = "https://ncaa-api.henrygd.me";
const ESPN_API_BASE = "https://site.api.espn.com/apis/site/v2/sports/lacrosse/mens-college-lacrosse";

interface CacheEntry<T> {
  data: T;
  timestamp: number;
}

const scoreboardCache = new Map<string, CacheEntry<ScrapedGame[]>>();
const boxscoreCache = new Map<string, CacheEntry<{ teams: FaceoffTeamData[]; players: FaceoffPlayerData[] }>>();
const ncaaTeamStatsCache = new Map<string, CacheEntry<any>>();

const SCOREBOARD_TTL = 20_000;
const BOXSCORE_LIVE_TTL = 10_000;
const BOXSCORE_FINAL_TTL = 300_000;
const NCAA_STATS_TTL = 10_000;
const PBP_LIVE_TTL = 8_000;
const PBP_FINAL_TTL = 120_000;

function isCacheValid<T>(entry: CacheEntry<T> | undefined, ttl: number): entry is CacheEntry<T> {
  if (!entry) return false;
  return Date.now() - entry.timestamp < ttl;
}

interface ScrapedGame {
  awayTeam: string;
  homeTeam: string;
  awayScore: string;
  homeScore: string;
  awayRecord: string;
  homeRecord: string;
  gameState: string;
  contestId: string;
  gameId: string;
  awayLinescores: string[];
  homeLinescores: string[];
  startTime: string;
  espnGameId: string;
  statusDetail: string;
}

interface FaceoffTeamData {
  teamName: string;
  faceoffsWon: number;
  faceoffsLost: number;
}

interface FaceoffPlayerData {
  name: string;
  team: string;
  faceoffsWon: number;
  faceoffsLost: number;
  groundBalls: number;
}

function parseTeamAndRecord(raw: string): { name: string; record: string } {
  const match = raw.match(/^(.+?)\s*\((\d+-\d+)\)\s*$/);
  if (match) {
    return { name: match[1].trim(), record: match[2] };
  }
  return { name: raw.trim(), record: "" };
}

function parseGamesFromHTML(html: string): ScrapedGame[] {
  const games: ScrapedGame[] = [];

  const tableRegex = /<table[^>]*>([\s\S]*?)<\/table>/gi;
  const tables: string[] = [];
  let match;
  while ((match = tableRegex.exec(html)) !== null) {
    tables.push(match[1]);
  }

  for (const table of tables) {
    const teamMatches = [
      ...table.matchAll(/\/teams\/\d+[^>]*>\s*([^<]+)/g),
    ];
    if (teamMatches.length < 2) continue;

    const teams = teamMatches.map((m) => parseTeamAndRecord(m[1].trim()));

    const scoreMatches = [...table.matchAll(/<b>\s*(\d+)\s*<\/b>/g)];
    const totalScores = scoreMatches.map((m) => m[1]);

    const contestMatch = table.match(/contests\/(\d+)\/box_score/);
    const contestId = contestMatch ? contestMatch[1] : "";

    let gameState = "pre";
    const hasLiveIndicator = /livestream_connection_active/.test(table);
    const hasFinalIndicator = /Final/i.test(table) || /livestream_game_over/.test(table);

    if (hasFinalIndicator && !hasLiveIndicator) {
      gameState = "final";
    } else if (hasLiveIndicator) {
      gameState = "live";
    } else if (totalScores.length >= 2) {
      const awayS = parseInt(totalScores[0]) || 0;
      const homeS = parseInt(totalScores[1]) || 0;
      if (awayS === 0 && homeS === 0) {
        gameState = "pre";
      } else {
        gameState = "final";
      }
    }

    const rowRegex = /<tr[^>]*>([\s\S]*?)<\/tr>/gi;
    const rows: string[] = [];
    let rowMatch;
    while ((rowMatch = rowRegex.exec(table)) !== null) {
      rows.push(rowMatch[1]);
    }

    let awayLinescores: string[] = [];
    let homeLinescores: string[] = [];

    for (const row of rows) {
      if (!row.includes("/teams/")) continue;
      const periodScores = [...row.matchAll(/<td[^>]*>\s*(\d+)\s*<\/td>/g)].map(
        (m) => m[1]
      );
      if (awayLinescores.length === 0) {
        awayLinescores = periodScores;
      } else if (homeLinescores.length === 0) {
        homeLinescores = periodScores;
      }
    }

    const awayScore =
      totalScores.length >= 2
        ? totalScores[0]
        : awayLinescores.length > 0
        ? String(awayLinescores.reduce((a, b) => a + parseInt(b), 0))
        : "";
    const homeScore =
      totalScores.length >= 2
        ? totalScores[1]
        : homeLinescores.length > 0
        ? String(homeLinescores.reduce((a, b) => a + parseInt(b), 0))
        : "";

    if (awayScore === "" && homeScore === "" && gameState !== "pre") {
      gameState = "pre";
    }

    games.push({
      awayTeam: teams[0].name,
      homeTeam: teams[1].name,
      awayScore,
      homeScore,
      awayRecord: teams[0].record,
      homeRecord: teams[1].record,
      gameState,
      contestId,
      gameId: "",
      awayLinescores,
      homeLinescores,
      startTime: "",
      espnGameId: "",
      statusDetail: gameState === "live" ? "In Progress" : gameState === "final" ? "Final" : "",
    });
  }

  return games;
}

interface ESPNGame {
  awayTeam: string;
  homeTeam: string;
  awayScore: string;
  homeScore: string;
  awayRecord: string;
  homeRecord: string;
  gameState: string;
  statusDetail: string;
  espnGameId: string;
  startTime: string;
}

async function fetchESPNScoreboard(dateStr?: string): Promise<ESPNGame[]> {
  try {
    let url = `${ESPN_API_BASE}/scoreboard`;
    if (dateStr) {
      const cleaned = dateStr.replace(/[\/\-]/g, "");
      const parts = dateStr.split("/");
      if (parts.length === 3) {
        url += `?dates=${parts[2]}${parts[0]}${parts[1]}`;
      } else {
        url += `?dates=${cleaned}`;
      }
    }

    const response = await fetch(url, {
      headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
    });

    if (!response.ok) return [];

    const data = await response.json() as any;
    const events = data?.events || [];
    const games: ESPNGame[] = [];

    for (const event of events) {
      const competition = event.competitions?.[0];
      if (!competition) continue;

      const competitors = competition.competitors || [];
      const away = competitors.find((c: any) => c.homeAway === "away");
      const home = competitors.find((c: any) => c.homeAway === "home");

      if (!away || !home) continue;

      const status = event.status?.type?.name || "STATUS_SCHEDULED";
      let gameState = "pre";
      if (status === "STATUS_IN_PROGRESS" || status === "STATUS_HALFTIME") {
        gameState = "live";
      } else if (status === "STATUS_FINAL" || status === "STATUS_FINAL_OT") {
        gameState = "final";
      }

      games.push({
        awayTeam: away.team?.displayName || away.team?.name || "Unknown",
        homeTeam: home.team?.displayName || home.team?.name || "Unknown",
        awayScore: away.score || "0",
        homeScore: home.score || "0",
        awayRecord: away.records?.[0]?.summary || "",
        homeRecord: home.records?.[0]?.summary || "",
        gameState,
        statusDetail: event.status?.type?.shortDetail || event.status?.type?.detail || "",
        espnGameId: event.id || "",
        startTime: event.date || "",
      });
    }

    return games;
  } catch (error) {
    console.error("[ESPN] Scoreboard fetch failed:", error);
    return [];
  }
}

async function fetchNCAAAPIScoreboard(date: string, division: string): Promise<ScrapedGame[]> {
  try {
    const parts = date.split("/");
    if (parts.length !== 3) return [];
    const [month, day, year] = parts;
    const url = `${NCAA_API_BASE}/scoreboard/lacrosse-men/${division}/${year}/${month}/${day}/all-conf`;

    const response = await fetch(url, {
      headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
    });

    if (!response.ok) {
      console.error(`[NCAA-API] Scoreboard returned ${response.status}`);
      return [];
    }

    const data = await response.json() as any;
    const games: ScrapedGame[] = [];

    const rawGames = data?.games || [];

    for (const g of rawGames) {
      const game = g?.game || g;
      const away = game?.away || {};
      const home = game?.home || {};

      let gameState = "pre";
      const state = (game?.gameState || game?.currentPeriod || "").toLowerCase();
      const finalCheck = (game?.finalMessage || "").toLowerCase();

      if (finalCheck.includes("final") || state === "final") {
        gameState = "final";
      } else if (state && state !== "pre" && !state.includes("scheduled")) {
        gameState = "live";
      }

      const gameId = String(game?.gameID || game?.id || game?.contestId || "");

      games.push({
        awayTeam: away?.names?.short || away?.names?.full || away?.teamName || "Unknown",
        homeTeam: home?.names?.short || home?.names?.full || home?.teamName || "Unknown",
        awayScore: String(away?.score ?? ""),
        homeScore: String(home?.score ?? ""),
        awayRecord: away?.record || "",
        homeRecord: home?.record || "",
        gameState,
        contestId: "",
        gameId,
        awayLinescores: [],
        homeLinescores: [],
        startTime: game?.startTime || game?.startDate || "",
        espnGameId: "",
        statusDetail: game?.currentPeriod || finalCheck || "",
      });
    }

    return games;
  } catch (error) {
    console.error("[NCAA-API] Scoreboard fetch failed:", error);
    return [];
  }
}

function fuzzyTeamMatch(a: string, b: string): boolean {
  const normalize = (s: string) =>
    s.toLowerCase()
      .replace(/[^a-z\s]/g, "")
      .replace(/\s+/g, " ")
      .trim();

  const na = normalize(a);
  const nb = normalize(b);

  if (na === nb) return true;
  if (na.includes(nb) || nb.includes(na)) return true;

  const wordsA = na.split(" ");
  const wordsB = nb.split(" ");
  if (wordsA[0] === wordsB[0] && wordsA[0].length > 3) return true;

  return false;
}

async function fetchStatsNCAAScrape(gameDate: string, division: string): Promise<ScrapedGame[]> {
  const seasonDivId = SEASON_DIVISION_IDS[division];
  if (!seasonDivId) return [];

  const url = `https://stats.ncaa.org/season_divisions/${seasonDivId}/livestream_scoreboards?utf8=%E2%9C%93&game_date=${encodeURIComponent(
    gameDate
  )}&conference_id=0&commit=Submit`;

  try {
    const response = await fetch(url, {
      headers: {
        "User-Agent":
          "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
        Accept: "text/html",
      },
    });

    if (!response.ok) {
      console.error(`[stats.ncaa.org] Returned ${response.status} — season_division ID ${seasonDivId} may be outdated`);
      return [];
    }

    const html = await response.text();
    return parseGamesFromHTML(html);
  } catch (error) {
    console.error("[stats.ncaa.org] Scrape failed:", error);
    return [];
  }
}

app.get("/scoreboard/:division", async (c) => {
  const division = c.req.param("division").toLowerCase();
  const dateParam = c.req.query("date");

  if (!["d1", "d2", "d3"].includes(division)) {
    return c.json({ error: "Invalid division. Use d1, d2, or d3." }, 400);
  }

  let gameDate: string;
  if (dateParam) {
    const parts = dateParam.split("-");
    if (parts.length === 3) {
      gameDate = `${parts[1]}/${parts[2]}/${parts[0]}`;
    } else {
      gameDate = dateParam;
    }
  } else {
    const now = new Date();
    const eastern = new Date(
      now.toLocaleString("en-US", { timeZone: "America/New_York" })
    );
    const month = String(eastern.getMonth() + 1).padStart(2, "0");
    const day = String(eastern.getDate()).padStart(2, "0");
    const year = eastern.getFullYear();
    gameDate = `${month}/${day}/${year}`;
  }

  const cacheKey = `${division}-${gameDate}`;
  const cached = scoreboardCache.get(cacheKey);
  if (isCacheValid(cached, SCOREBOARD_TTL)) {
    return c.json({
      division,
      date: gameDate,
      games: cached.data,
      scrapedAt: new Date(cached.timestamp).toISOString(),
      cached: true,
    });
  }

  const [ncaaApiGames, espnGames, scrapedGames] = await Promise.all([
    fetchNCAAAPIScoreboard(gameDate, division),
    division === "d1" ? fetchESPNScoreboard(gameDate) : Promise.resolve([]),
    fetchStatsNCAAScrape(gameDate, division),
  ]);

  console.log(`[Scoreboard] Sources returned: NCAA-API=${ncaaApiGames.length}, ESPN=${espnGames.length}, Scrape=${scrapedGames.length}`);

  let games: ScrapedGame[] = [];

  if (ncaaApiGames.length > 0) {
    games = ncaaApiGames;

    for (const game of games) {
      const espnMatch = espnGames.find(
        (e) => fuzzyTeamMatch(e.homeTeam, game.homeTeam)
      );
      if (espnMatch) {
        game.espnGameId = espnMatch.espnGameId;
        game.statusDetail = espnMatch.statusDetail || game.statusDetail;
        game.startTime = espnMatch.startTime || game.startTime;
        if (espnMatch.gameState === "live") {
          game.gameState = "live";
          game.awayScore = espnMatch.awayScore || game.awayScore;
          game.homeScore = espnMatch.homeScore || game.homeScore;
        }
        if (espnMatch.awayRecord) game.awayRecord = espnMatch.awayRecord;
        if (espnMatch.homeRecord) game.homeRecord = espnMatch.homeRecord;
      }
    }

    for (const game of games) {
      const scraped = scrapedGames.find(
        (s) => fuzzyTeamMatch(s.homeTeam, game.homeTeam)
      );
      if (scraped?.contestId) {
        game.contestId = scraped.contestId;
        if (scraped.awayLinescores.length > 0) game.awayLinescores = scraped.awayLinescores;
        if (scraped.homeLinescores.length > 0) game.homeLinescores = scraped.homeLinescores;
      }
    }
  } else if (scrapedGames.length > 0) {
    games = scrapedGames;
    for (const game of games) {
      const espnMatch = espnGames.find(
        (e) => fuzzyTeamMatch(e.homeTeam, game.homeTeam)
      );
      if (espnMatch) {
        game.espnGameId = espnMatch.espnGameId;
        game.statusDetail = espnMatch.statusDetail || game.statusDetail;
        game.startTime = espnMatch.startTime || game.startTime;
        if (espnMatch.gameState === "live") {
          game.gameState = "live";
        }
      }
    }
  } else if (espnGames.length > 0) {
    games = espnGames.map((e) => ({
      ...e,
      contestId: "",
      gameId: "",
      awayLinescores: [],
      homeLinescores: [],
    }));
  }

  scoreboardCache.set(cacheKey, { data: games, timestamp: Date.now() });

  return c.json({
    division,
    date: gameDate,
    games,
    sources: {
      ncaaApi: ncaaApiGames.length,
      espn: espnGames.length,
      scrape: scrapedGames.length,
    },
    scrapedAt: new Date().toISOString(),
  });
});

app.get("/boxscore/:contestId", async (c) => {
  const contestId = c.req.param("contestId");

  const cached = boxscoreCache.get(contestId);
  if (cached) {
    const hasFOData = cached.data.teams.length > 0 && cached.data.teams.some(t => t.faceoffsWon > 0);
    const ttl = hasFOData ? BOXSCORE_FINAL_TTL : BOXSCORE_LIVE_TTL;
    if (isCacheValid(cached, ttl)) {
      return c.json({
        contestId,
        faceoffs: cached.data,
        scrapedAt: new Date(cached.timestamp).toISOString(),
        cached: true,
      });
    }
  }

  const url = `https://stats.ncaa.org/contests/${contestId}/box_score`;

  try {
    const response = await fetch(url, {
      headers: {
        "User-Agent":
          "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
        Accept: "text/html",
      },
    });

    if (!response.ok) {
      console.error(`[Boxscore] Contest ${contestId} returned ${response.status}`);
      return c.json({ error: "Failed to fetch box score", status: response.status }, 502);
    }

    const html = await response.text();
    const faceoffData = parseFaceoffFromBoxscore(html);

    boxscoreCache.set(contestId, { data: faceoffData, timestamp: Date.now() });

    return c.json({
      contestId,
      faceoffs: faceoffData,
      scrapedAt: new Date().toISOString(),
    });
  } catch (error) {
    console.error(`[Boxscore] Error for contest ${contestId}:`, error);
    return c.json({ error: "Scraper error", message: String(error) }, 500);
  }
});

app.get("/ncaa-team-stats/:gameId", async (c) => {
  const gameId = c.req.param("gameId");

  const cached = ncaaTeamStatsCache.get(gameId);
  if (isCacheValid(cached, NCAA_STATS_TTL)) {
    return c.json({ ...cached.data, cached: true });
  }

  try {
    const response = await fetch(`${NCAA_API_BASE}/game/${gameId}/team-stats`, {
      headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
    });

    if (!response.ok) {
      return c.json({ error: "NCAA API unavailable", status: response.status }, 502);
    }

    const data = await response.json();
    ncaaTeamStatsCache.set(gameId, { data, timestamp: Date.now() });
    return c.json(data);
  } catch (error) {
    return c.json({ error: "NCAA API error", message: String(error) }, 500);
  }
});

app.get("/ncaa-boxscore/:gameId", async (c) => {
  const gameId = c.req.param("gameId");

  const cacheKey = `ncaa-bs-${gameId}`;
  const cached = ncaaTeamStatsCache.get(cacheKey);
  if (isCacheValid(cached, NCAA_STATS_TTL)) {
    return c.json({ ...cached.data, cached: true });
  }

  try {
    const response = await fetch(`${NCAA_API_BASE}/game/${gameId}/boxscore`, {
      headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
    });

    if (!response.ok) {
      return c.json({ error: "NCAA API unavailable", status: response.status }, 502);
    }

    const data = await response.json();
    ncaaTeamStatsCache.set(cacheKey, { data, timestamp: Date.now() });
    return c.json(data);
  } catch (error) {
    return c.json({ error: "NCAA API error", message: String(error) }, 500);
  }
});

app.get("/faceoff-stats/:gameId", async (c) => {
  const gameId = c.req.param("gameId");
  const contestId = c.req.query("contestId") || "";

  const results: { source: string; homeFOWon: number; awayFOWon: number; total: number; teams: FaceoffTeamData[]; players: FaceoffPlayerData[] }[] = [];
  const errors: { source: string; error: string }[] = [];

  const fetchPromises: Promise<void>[] = [];

  fetchPromises.push(
    (async () => {
      try {
        const res = await fetch(`${NCAA_API_BASE}/game/${gameId}/team-stats`, {
          headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
        });
        if (!res.ok) {
          errors.push({ source: "ncaa-team-stats", error: `HTTP ${res.status}` });
          return;
        }
        const data = await res.json() as any;
        const teams = data.teams || [];
        const boxscores = data.teamBoxscore || [];
        let homeTeamId: number | undefined;
        let awayTeamId: number | undefined;
        for (const t of teams) {
          if (t.isHome) homeTeamId = parseInt(t.teamId);
          else awayTeamId = parseInt(t.teamId);
        }
        let homeFO = 0, awayFO = 0;
        for (const bs of boxscores) {
          const won = parseInt(bs.teamStats?.faceoffsWon || "0") || 0;
          if (bs.teamId === homeTeamId) homeFO = won;
          else if (bs.teamId === awayTeamId) awayFO = won;
        }
        if (homeFO + awayFO > 0) {
          results.push({ source: "ncaa-team-stats", homeFOWon: homeFO, awayFOWon: awayFO, total: homeFO + awayFO, teams: [], players: [] });
        }
      } catch (e) {
        errors.push({ source: "ncaa-team-stats", error: String(e) });
      }
    })()
  );

  fetchPromises.push(
    (async () => {
      try {
        const res = await fetch(`${NCAA_API_BASE}/game/${gameId}/boxscore`, {
          headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
        });
        if (!res.ok) {
          errors.push({ source: "ncaa-boxscore", error: `HTTP ${res.status}` });
          return;
        }
        const data = await res.json() as any;
        const teams = data.teams || [];
        const boxscores = data.teamBoxscore || [];
        let homeTeamId: number | undefined;
        let awayTeamId: number | undefined;
        for (const t of teams) {
          const tid = parseInt(t.teamId);
          if (t.isHome) homeTeamId = tid;
          else awayTeamId = tid;
        }
        let homeFO = 0, awayFO = 0;
        for (const bs of boxscores) {
          const won = parseInt(bs.teamStats?.faceoffsWon || "0") || 0;
          if (bs.teamId === homeTeamId) homeFO = won;
          else if (bs.teamId === awayTeamId) awayFO = won;
        }
        if (homeFO + awayFO > 0) {
          results.push({ source: "ncaa-boxscore", homeFOWon: homeFO, awayFOWon: awayFO, total: homeFO + awayFO, teams: [], players: [] });
        }
      } catch (e) {
        errors.push({ source: "ncaa-boxscore", error: String(e) });
      }
    })()
  );

  if (contestId) {
    fetchPromises.push(
      (async () => {
        try {
          const res = await fetch(`https://stats.ncaa.org/contests/${contestId}/box_score`, {
            headers: {
              "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
              Accept: "text/html",
            },
          });
          if (!res.ok) {
            errors.push({ source: "stats-ncaa-scrape", error: `HTTP ${res.status}` });
            return;
          }
          const html = await res.text();
          const parsed = parseFaceoffFromBoxscore(html);
          const total = parsed.teams.reduce((sum, t) => sum + t.faceoffsWon, 0);
          if (total > 0) {
            results.push({
              source: "stats-ncaa-scrape",
              homeFOWon: parsed.teams[1]?.faceoffsWon || 0,
              awayFOWon: parsed.teams[0]?.faceoffsWon || 0,
              total,
              teams: parsed.teams,
              players: parsed.players,
            });
          }
        } catch (e) {
          errors.push({ source: "stats-ncaa-scrape", error: String(e) });
        }
      })()
    );
  }

  fetchPromises.push(
    (async () => {
      try {
        const pbpCacheKey = `pbp-${gameId}`;
        const cachedPbp = ncaaTeamStatsCache.get(pbpCacheKey);
        let pbpData: any;
        if (isCacheValid(cachedPbp, PBP_LIVE_TTL)) {
          pbpData = cachedPbp.data;
        } else {
          const res = await fetch(`${NCAA_API_BASE}/game/${gameId}/play-by-play`, {
            headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
          });
          if (!res.ok) {
            errors.push({ source: "ncaa-play-by-play", error: `HTTP ${res.status}` });
            return;
          }
          pbpData = await res.json();
          ncaaTeamStatsCache.set(pbpCacheKey, { data: pbpData, timestamp: Date.now() });
        }
        const foResult = countFaceoffsFromPBP(pbpData);
        if (foResult.total > 0) {
          results.push({
            source: "ncaa-play-by-play",
            homeFOWon: foResult.homeFOWon,
            awayFOWon: foResult.awayFOWon,
            total: foResult.total,
            teams: [],
            players: [],
          });
        }
      } catch (e) {
        errors.push({ source: "ncaa-play-by-play", error: String(e) });
      }
    })()
  );

  await Promise.all(fetchPromises);

  const best = results.sort((a, b) => b.total - a.total)[0];

  return c.json({
    gameId,
    contestId,
    hasFaceoffData: !!best,
    faceoffs: best || { source: "none", homeFOWon: 0, awayFOWon: 0, total: 0, teams: [], players: [] },
    allSources: results.map(r => ({ source: r.source, total: r.total })),
    errors: errors.length > 0 ? errors : undefined,
    fetchedAt: new Date().toISOString(),
  });
});

app.get("/health", async (c) => {
  const checks: Record<string, string> = {};

  try {
    const res = await fetch(`${NCAA_API_BASE}/scoreboard/lacrosse-men/d1`, {
      headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
    });
    checks.ncaaApi = res.ok ? "OK" : `HTTP ${res.status}`;
  } catch (e) {
    checks.ncaaApi = `FAIL: ${String(e)}`;
  }

  try {
    const res = await fetch(`${ESPN_API_BASE}/scoreboard`, {
      headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
    });
    checks.espnApi = res.ok ? "OK" : `HTTP ${res.status}`;
  } catch (e) {
    checks.espnApi = `FAIL: ${String(e)}`;
  }

  try {
    const testId = SEASON_DIVISION_IDS["d1"];
    const res = await fetch(`https://stats.ncaa.org/season_divisions/${testId}/livestream_scoreboards`, {
      headers: { "User-Agent": "Mozilla/5.0", Accept: "text/html" },
    });
    checks.statsNcaa = res.ok ? "OK" : `HTTP ${res.status} — Season division ID ${testId} may be outdated!`;
  } catch (e) {
    checks.statsNcaa = `FAIL: ${String(e)}`;
  }

  const allOk = Object.values(checks).every(v => v === "OK");

  return c.json({
    status: allOk ? "healthy" : "degraded",
    checks,
    seasonDivisionIds: SEASON_DIVISION_IDS,
    timestamp: new Date().toISOString(),
  });
});

function countFaceoffsFromPBP(pbpData: any): { homeFOWon: number; awayFOWon: number; total: number } {
  const teams = pbpData?.teams || [];
  const periods = pbpData?.periods || [];

  let homeTeamId: string | undefined;
  let awayTeamId: string | undefined;
  for (const t of teams) {
    if (t.isHome) homeTeamId = String(t.teamId);
    else awayTeamId = String(t.teamId);
  }

  const teamWins: Record<string, number> = {};
  let total = 0;

  for (const period of periods) {
    for (const stat of (period.playbyplayStats || [])) {
      const statTeamId = stat.teamId != null ? String(stat.teamId) : undefined;
      for (const play of (stat.plays || [])) {
        const text = (play.playText || "").toLowerCase();
        if (text.startsWith("faceoff") && text.includes("won by")) {
          total++;
          if (statTeamId) {
            teamWins[statTeamId] = (teamWins[statTeamId] || 0) + 1;
          }
        }
      }
    }
  }

  const homeFO = homeTeamId ? (teamWins[homeTeamId] || 0) : 0;
  const awayFO = awayTeamId ? (teamWins[awayTeamId] || 0) : 0;
  return { homeFOWon: homeFO, awayFOWon: awayFO, total };
}

function parseFaceoffFromBoxscore(html: string): {
  teams: FaceoffTeamData[];
  players: FaceoffPlayerData[];
} {
  const teams: FaceoffTeamData[] = [];
  const players: FaceoffPlayerData[] = [];

  const teamFOPatterns = [
    /Faceoffs?\s*Won[^<]*<[^>]*>\s*(\d+)/gi,
    /FO\s*Won[^<]*<[^>]*>\s*(\d+)/gi,
    /FOW[^<]*<[^>]*>\s*(\d+)/gi,
    /Faceoffs?[^<]*<[^>]*>\s*(\d+)/gi,
  ];

  let teamFOMatches: RegExpMatchArray[] = [];
  for (const pattern of teamFOPatterns) {
    teamFOMatches = [...html.matchAll(pattern)];
    if (teamFOMatches.length >= 2) break;
  }

  const teamNameMatches = [...html.matchAll(/<th[^>]*colspan[^>]*>([^<]+)/gi)];
  const teamNames = teamNameMatches
    .map((m) => m[1].trim())
    .filter((n) => n.length > 1 && !/^\d+$/.test(n) && !/period|quarter|half|total|stat/i.test(n));

  for (let i = 0; i < teamFOMatches.length && i < 2; i++) {
    teams.push({
      teamName: teamNames[i] || `Team ${i + 1}`,
      faceoffsWon: parseInt(teamFOMatches[i][1]) || 0,
      faceoffsLost: 0,
    });
  }

  if (teams.length === 2) {
    teams[0].faceoffsLost = teams[1].faceoffsWon;
    teams[1].faceoffsLost = teams[0].faceoffsWon;
  }

  const tableBlocks = html.split(/<table[^>]*>/i).slice(1);
  for (const block of tableBlocks) {
    const headerMatch = block.match(/<th[^>]*colspan[^>]*>([^<]+)/i);
    const currentTeam = headerMatch ? headerMatch[1].trim() : "Unknown";

    const headerRow = block.match(/<tr[^>]*>([\s\S]*?)<\/tr>/i);
    if (!headerRow) continue;

    const headers = [...headerRow[1].matchAll(/<t[hd][^>]*>([\s\S]*?)<\/t[hd]>/gi)].map(
      (m) => m[1].replace(/<[^>]*>/g, "").trim().toLowerCase()
    );

    const foWonIdx = headers.findIndex((h) => /^(fo\s*won|fow|faceoffs?\s*won)$/.test(h));
    const foLostIdx = headers.findIndex((h) => /^(fo\s*lost|fol|faceoffs?\s*lost)$/.test(h));
    const gbIdx = headers.findIndex((h) => /^(gb|ground\s*balls?)$/.test(h));
    const nameIdx = headers.findIndex((h) => h === "player" || h === "name" || h === "");

    if (foWonIdx === -1 && foLostIdx === -1) continue;

    const rows = [...block.matchAll(/<tr[^>]*>([\s\S]*?)<\/tr>/gi)].slice(1);
    for (const row of rows) {
      const cells = [...row[1].matchAll(/<td[^>]*>([\s\S]*?)<\/td>/gi)].map(
        (m) => m[1].replace(/<[^>]*>/g, "").trim()
      );
      if (cells.length < Math.max(foWonIdx, foLostIdx, 0) + 1) continue;

      const foWon = foWonIdx >= 0 ? parseInt(cells[foWonIdx]) || 0 : 0;
      const foLost = foLostIdx >= 0 ? parseInt(cells[foLostIdx]) || 0 : 0;
      const gb = gbIdx >= 0 ? parseInt(cells[gbIdx]) || 0 : 0;

      if (foWon === 0 && foLost === 0) continue;

      let playerName = "Unknown";
      const nameCell = row[1].match(/<a[^>]*>([^<]+)<\/a>/);
      if (nameCell) {
        playerName = nameCell[1].trim();
      } else if (nameIdx >= 0 && cells[nameIdx]) {
        playerName = cells[nameIdx];
      } else if (cells[0]) {
        playerName = cells[0];
      }

      if (/^(totals?|team|total)$/i.test(playerName)) continue;

      players.push({
        name: playerName,
        team: currentTeam,
        faceoffsWon: foWon,
        faceoffsLost: foLost,
        groundBalls: gb,
      });
    }
  }

  if (teams.length === 0 && players.length > 0) {
    const teamMap = new Map<string, { won: number; lost: number }>();
    for (const p of players) {
      const existing = teamMap.get(p.team) || { won: 0, lost: 0 };
      existing.won += p.faceoffsWon;
      existing.lost += p.faceoffsLost;
      teamMap.set(p.team, existing);
    }
    for (const [name, stats] of teamMap) {
      teams.push({
        teamName: name,
        faceoffsWon: stats.won,
        faceoffsLost: stats.lost,
      });
    }
  }

  return { teams, players };
}

export default app;

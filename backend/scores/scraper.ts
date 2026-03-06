import { Hono } from "hono";

const app = new Hono();

const SEASON_DIVISION_IDS: Record<string, number> = {
  d1: 18723,
  d2: 18724,
  d3: 18725,
};

interface ScrapedGame {
  awayTeam: string;
  homeTeam: string;
  awayScore: string;
  homeScore: string;
  awayRecord: string;
  homeRecord: string;
  gameState: string;
  contestId: string;
  awayLinescores: string[];
  homeLinescores: string[];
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
    if (/Final/i.test(table) || /livestream_game_over/.test(table)) {
      gameState = "final";
    } else if (/livestream_connection_active/.test(table)) {
      gameState = "live";
    } else if (totalScores.length >= 2) {
      gameState = "final";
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
      awayLinescores,
      homeLinescores,
    });
  }

  return games;
}

app.get("/scoreboard/:division", async (c) => {
  const division = c.req.param("division").toLowerCase();
  const dateParam = c.req.query("date");

  const seasonDivId = SEASON_DIVISION_IDS[division];
  if (!seasonDivId) {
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
      return c.json(
        { error: "Failed to fetch NCAA stats", status: response.status },
        502
      );
    }

    const html = await response.text();
    const games = parseGamesFromHTML(html);

    return c.json({
      division,
      date: gameDate,
      games,
      scrapedAt: new Date().toISOString(),
    });
  } catch (error) {
    return c.json(
      { error: "Scraper error", message: String(error) },
      500
    );
  }
});

app.get("/boxscore/:contestId", async (c) => {
  const contestId = c.req.param("contestId");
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
      return c.json({ error: "Failed to fetch box score" }, 502);
    }

    const html = await response.text();
    const faceoffData = parseFaceoffFromBoxscore(html);

    return c.json({
      contestId,
      faceoffs: faceoffData,
      scrapedAt: new Date().toISOString(),
    });
  } catch (error) {
    return c.json({ error: "Scraper error", message: String(error) }, 500);
  }
});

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

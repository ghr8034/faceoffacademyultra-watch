import * as z from "zod";
import { createTRPCRouter, publicProcedure } from "../create-context";

interface GameSubscription {
  deviceToken: string;
  gameId: string;
  homeTeam: string;
  awayTeam: string;
  subscribedAt: string;
}

interface GameScoreState {
  homeScore: number;
  awayScore: number;
  period: string;
  clock: string;
  gameState: string;
  notifiedQuarters: Set<string>;
  lastGoalNotifyTime: number;
}

const gameSubscriptions: Map<string, GameSubscription[]> = new Map();
const gameScoreStates: Map<string, GameScoreState> = new Map();
let monitoringInterval: ReturnType<typeof setInterval> | null = null;

function getSubscriptionsForGame(gameId: string): GameSubscription[] {
  return gameSubscriptions.get(gameId) || [];
}

function getAllSubscribedGameIds(): string[] {
  return Array.from(gameSubscriptions.keys()).filter(
    (id) => (gameSubscriptions.get(id)?.length || 0) > 0
  );
}

async function sendPushToDevice(
  deviceToken: string,
  title: string,
  body: string
): Promise<boolean> {
  const apnsKeyId = process.env.APNS_KEY_ID;
  const apnsTeamId = process.env.APNS_TEAM_ID;
  const apnsKey = process.env.APNS_SIGNING_KEY;
  const bundleId = process.env.BUNDLE_ID || "app.rork.faceoffacademy-clone";

  if (!apnsKeyId || !apnsTeamId || !apnsKey) return false;

  try {
    const jwt = await generateAPNsJWT(apnsTeamId, apnsKeyId, apnsKey);
    const payload = {
      aps: {
        alert: { title, body },
        sound: "default",
        badge: 1,
      },
    };

    const response = await fetch(
      `https://api.push.apple.com/3/device/${deviceToken}`,
      {
        method: "POST",
        headers: {
          authorization: `bearer ${jwt}`,
          "apns-topic": bundleId,
          "apns-push-type": "alert",
          "apns-priority": "10",
          "content-type": "application/json",
        },
        body: JSON.stringify(payload),
      }
    );

    return response.ok;
  } catch {
    return false;
  }
}

async function notifySubscribers(
  gameId: string,
  title: string,
  body: string
): Promise<number> {
  const subs = getSubscriptionsForGame(gameId);
  let sent = 0;
  const uniqueTokens = [...new Set(subs.map((s) => s.deviceToken))];
  for (const token of uniqueTokens) {
    const ok = await sendPushToDevice(token, title, body);
    if (ok) sent++;
  }
  return sent;
}

function isInFinalMinutes(clock: string, period: string): boolean {
  const p = period.toLowerCase();
  const isFourthOrOT =
    p.includes("4") || p.includes("q4") || p.includes("ot") || p.includes("overtime");
  if (!isFourthOrOT) return false;
  if (!clock || clock.trim() === "") return true;
  const parts = clock.split(":").map(Number);
  if (parts.length !== 2) return true;
  const totalSeconds = parts[0] * 60 + parts[1];
  return totalSeconds <= 300;
}

function detectQuarterEnd(
  oldPeriod: string,
  newPeriod: string
): string | null {
  const old = oldPeriod.toLowerCase().trim();
  const nw = newPeriod.toLowerCase().trim();
  if (old === nw || !old) return null;
  const periodNames = [
    "1st", "2nd", "3rd", "4th", "ot",
    "q1", "q2", "q3", "q4",
  ];
  const oldIsPeriod = periodNames.some((p) => old.includes(p));
  const newIsPeriod = periodNames.some((p) => nw.includes(p));
  if (oldIsPeriod && newIsPeriod) return oldPeriod;
  return null;
}

async function checkGameScores(): Promise<void> {
  const gameIds = getAllSubscribedGameIds();
  if (gameIds.length === 0) return;

  const espnUrl =
    "https://site.api.espn.com/apis/site/v2/sports/lacrosse/mens-college-lacrosse/scoreboard";

  try {
    const res = await fetch(`${espnUrl}?limit=100`, {
      headers: { "User-Agent": "FaceOffAcademyAPI/1.0" },
    });
    if (!res.ok) return;
    const data = (await res.json()) as any;
    const events = data.events || [];

    for (const event of events) {
      const eventId = event.id;
      if (!gameIds.includes(eventId)) continue;

      const competition = event.competitions?.[0];
      if (!competition) continue;

      const competitors = competition.competitors || [];
      const home = competitors.find((c: any) => c.homeAway === "home");
      const away = competitors.find((c: any) => c.homeAway === "away");
      if (!home || !away) continue;

      const status = event.status;
      const stateRaw = status?.type?.state || "pre";
      const gameState =
        stateRaw === "in" ? "live" : stateRaw === "post" ? "final" : "pre";

      if (gameState === "pre") continue;

      const homeScore = parseInt(home.score || "0") || 0;
      const awayScore = parseInt(away.score || "0") || 0;
      const period = formatPeriod(status?.period);
      const clock = status?.displayClock || "";

      const homeTeam =
        home.team?.shortDisplayName || home.team?.abbreviation || "Home";
      const awayTeam =
        away.team?.shortDisplayName || away.team?.abbreviation || "Away";
      const matchTitle = `${awayTeam} vs ${homeTeam}`;

      const prev = gameScoreStates.get(eventId);

      if (!prev) {
        gameScoreStates.set(eventId, {
          homeScore,
          awayScore,
          period,
          clock,
          gameState,
          notifiedQuarters: new Set(),
          lastGoalNotifyTime: 0,
        });
        continue;
      }

      const homeScored = homeScore - prev.homeScore;
      const awayScored = awayScore - prev.awayScore;

      if (homeScored > 0 && isInFinalMinutes(clock, period)) {
        const goalText = homeScored > 1 ? `${homeScored} goals` : "GOAL";
        await notifySubscribers(
          eventId,
          matchTitle,
          `${homeTeam} ${goalText}! Score: ${awayScore} - ${homeScore}`
        );
      }
      if (awayScored > 0 && isInFinalMinutes(clock, period)) {
        const goalText = awayScored > 1 ? `${awayScored} goals` : "GOAL";
        await notifySubscribers(
          eventId,
          matchTitle,
          `${awayTeam} ${goalText}! Score: ${awayScore} - ${homeScore}`
        );
      }

      if (gameState === "final" && prev.gameState !== "final") {
        await notifySubscribers(
          eventId,
          matchTitle,
          `Final Score: ${awayScore} - ${homeScore}`
        );
      } else if (period !== prev.period) {
        const ended = detectQuarterEnd(prev.period, period);
        if (ended && !prev.notifiedQuarters.has(ended)) {
          prev.notifiedQuarters.add(ended);
          await notifySubscribers(
            eventId,
            matchTitle,
            `End of ${ended} — Score: ${awayScore} - ${homeScore}`
          );
        }
      }

      prev.homeScore = homeScore;
      prev.awayScore = awayScore;
      prev.period = period;
      prev.clock = clock;
      prev.gameState = gameState;

      if (gameState === "final") {
        setTimeout(() => {
          gameSubscriptions.delete(eventId);
          gameScoreStates.delete(eventId);
        }, 60000);
      }
    }
  } catch {}
}

function startMonitoring(): void {
  if (monitoringInterval) return;
  monitoringInterval = setInterval(() => {
    checkGameScores();
  }, 15000);
  checkGameScores();
}

function stopMonitoringIfEmpty(): void {
  if (getAllSubscribedGameIds().length === 0 && monitoringInterval) {
    clearInterval(monitoringInterval);
    monitoringInterval = null;
  }
}

function formatPeriod(period: number | undefined): string {
  if (!period || period <= 0) return "";
  switch (period) {
    case 1: return "Q1";
    case 2: return "Q2";
    case 3: return "Q3";
    case 4: return "Q4";
    default: return `OT${period > 5 ? period - 4 : ""}`;
  }
}

async function generateAPNsJWT(
  teamId: string,
  keyId: string,
  signingKey: string
): Promise<string> {
  const header = btoa(JSON.stringify({ alg: "ES256", kid: keyId }))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");

  const now = Math.floor(Date.now() / 1000);
  const claims = btoa(JSON.stringify({ iss: teamId, iat: now }))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");

  const unsignedToken = `${header}.${claims}`;

  const keyData = signingKey
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s/g, "");

  const binaryKey = Uint8Array.from(atob(keyData), (c) => c.charCodeAt(0));

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    binaryKey,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"]
  );

  const signature = await crypto.subtle.sign(
    { name: "ECDSA", hash: "SHA-256" },
    cryptoKey,
    new TextEncoder().encode(unsignedToken)
  );

  const sig = btoa(String.fromCharCode(...new Uint8Array(signature)))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");

  return `${unsignedToken}.${sig}`;
}

export const gameAlertsRouter = createTRPCRouter({
  subscribeToGame: publicProcedure
    .input(
      z.object({
        deviceToken: z.string().min(1),
        gameId: z.string().min(1),
        homeTeam: z.string().min(1),
        awayTeam: z.string().min(1),
      })
    )
    .mutation(({ input }) => {
      const existing = gameSubscriptions.get(input.gameId) || [];
      const alreadySubscribed = existing.some(
        (s) => s.deviceToken === input.deviceToken
      );
      if (!alreadySubscribed) {
        existing.push({
          deviceToken: input.deviceToken,
          gameId: input.gameId,
          homeTeam: input.homeTeam,
          awayTeam: input.awayTeam,
          subscribedAt: new Date().toISOString(),
        });
        gameSubscriptions.set(input.gameId, existing);
      }
      startMonitoring();
      return {
        success: true,
        message: `Subscribed to alerts for ${input.awayTeam} vs ${input.homeTeam}`,
      };
    }),

  unsubscribeFromGame: publicProcedure
    .input(
      z.object({
        deviceToken: z.string().min(1),
        gameId: z.string().min(1),
      })
    )
    .mutation(({ input }) => {
      const existing = gameSubscriptions.get(input.gameId) || [];
      const filtered = existing.filter(
        (s) => s.deviceToken !== input.deviceToken
      );
      if (filtered.length > 0) {
        gameSubscriptions.set(input.gameId, filtered);
      } else {
        gameSubscriptions.delete(input.gameId);
        gameScoreStates.delete(input.gameId);
      }
      stopMonitoringIfEmpty();
      return { success: true };
    }),

  getSubscriptions: publicProcedure
    .input(z.object({ deviceToken: z.string().min(1) }))
    .query(({ input }) => {
      const allSubs: { gameId: string; homeTeam: string; awayTeam: string }[] = [];
      for (const [gameId, subs] of gameSubscriptions) {
        const match = subs.find((s) => s.deviceToken === input.deviceToken);
        if (match) {
          allSubs.push({
            gameId,
            homeTeam: match.homeTeam,
            awayTeam: match.awayTeam,
          });
        }
      }
      return { subscriptions: allSubs };
    }),

  getMonitoringStatus: publicProcedure.query(() => {
    return {
      isMonitoring: monitoringInterval !== null,
      trackedGames: getAllSubscribedGameIds().length,
      totalSubscriptions: Array.from(gameSubscriptions.values()).reduce(
        (sum, subs) => sum + subs.length,
        0
      ),
    };
  }),
});

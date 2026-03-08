import { createTRPCRouter } from "./create-context";
import { notificationsRouter } from "./routes/notifications";
import { gameAlertsRouter } from "./routes/game-alerts";

export const appRouter = createTRPCRouter({
  notifications: notificationsRouter,
  gameAlerts: gameAlertsRouter,
});

export type AppRouter = typeof appRouter;

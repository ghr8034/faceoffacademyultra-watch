import { trpcServer } from "@hono/trpc-server";
import { Hono } from "hono";
import { cors } from "hono/cors";

import { appRouter } from "./trpc/app-router";
import { createContext } from "./trpc/create-context";
import admin from "./admin/dashboard";
import scores from "./scores/scraper";

const app = new Hono();

app.use("*", cors());

app.use(
  "/trpc/*",
  trpcServer({
    endpoint: "/api/trpc",
    router: appRouter,
    createContext,
  }),
);

app.route("/admin", admin);
app.route("/scores", scores);

app.get("/", (c) => {
  return c.json({ status: "ok", message: "FaceOff Academy API is running", version: "1.1" });
});

export default app;
